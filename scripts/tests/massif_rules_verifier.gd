extends SceneTree
## Paket A4 Schritt 2: Regel-Pruefer am Schaukasten (maps/schaukasten_gelaende.json, Massiv mit Landeplateau). Kopflos, aendert nichts.
## Prueft, dass die UNVERAENDERTEN Spielregeln mit dem neuen Aufbau (Entwurf A: Halde, Wandkrone T-1, Randfeld begehbar + Sichtsperre,
## Oberseite begehbar ohne Aufgang) das tun, was der Entwurf verlangt:
##  1. Sicht (los_system.gd, GDScript UND nativ): Boden<->Boden quer durchs Massiv gesperrt; Boden<->Figur innen oben gesperrt;
##     Boden<->Randfeld frei, Randfeld->Boden frei; Oberseite<->Oberseite auf demselben Plateau frei (kein Hindernis auf der Linie),
##     Oberseite->Boden (Linie ueber das Randfeld) gesperrt. Beide Rechnungen liefern dasselbe.
##  2. Wegsuche: Boden -> Oberseite "kein Weg" (HPA-Status no_component, GDScript und nativ; A* findet nichts) ohne Absturz und
##     in begrenzter Zeit; Oberseite -> Oberseite (Randfeld -> Landemitte) findet einen Weg, der oben bleibt.
##  3. Aussteigen (HexGroundAdmission) oben: sieben Figuren auf der Landemitte, alle oben; auf der gesperrten Krone abgelehnt.
##     Einsteigen oben: Weg zum Schiff (Landemitte samt Rumpffeldern) nur ueber freie Oberseitenfelder.
##  4. Landepruefung (FieldLandingContract): Landemitten (Ring >= 7) ok, Ring 5/6 ok, Randfeld, Krone, Halde abgelehnt.
## Ausgabe: MASSIF_RULES passed=N failed=M
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const REG = preload("res://scripts/terrain/terrain_registry.gd")
const LOS = preload("res://scripts/core/los_system.gd")
const PATH = preload("res://scripts/terrain/terrain_pathfinder.gd")
const HPA = preload("res://scripts/terrain/hpa_pathfinder.gd")
const GRAPH = preload("res://scripts/terrain/hpa_navigation_graph.gd")
const NATIVE = preload("res://scripts/terrain/native_navigation.gd")
const CONNECTIVITY = preload("res://scripts/terrain/terrain_connectivity.gd")
const ADMISSION = preload("res://scripts/mission/hex_ground_admission.gd")
const LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const MAP := "res://maps/schaukasten_gelaende.json"
const S2 := 1.4142135623730951
const PAD_UW := Vector2(21.5, 17.5)
## Obergrenze fuer die Wegsuche ohne Weg (Sekunden). Der GDScript-A* durchsucht die ganze Bodenflaeche (~50 000 Felder).
const NO_PATH_SECONDS_MAX := 60.0

var _passed := 0
var _failed := 0
var _registry: Node = null
var _lay = null
var _by_cell := {}
var _terr := {}


func _init() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		print("MASSIF_RULES_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _uw_plane(u: float, w: float) -> Vector2:
	return Vector2((u + w) / S2, (w - u) / S2)


func _nearest(u: float, w: float, filter: Callable) -> Vector2i:
	var plane := _uw_plane(u, w)
	var best := Vector2i.ZERO
	var best_d := 1.0e18
	for tile in _by_cell.values():
		var cell: Vector2i = tile.grid_position
		if not filter.call(cell, tile):
			continue
		var d := HEX.axial_to_plane(Vector2(cell)).distance_to(plane)
		if d < best_d:
			best_d = d
			best = cell
	return best


func _run() -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if not _check(map != null and not map.has_load_issue(), "Karte laedt"):
		print("MASSIF_RULES passed=%d failed=%d" % [_passed, _failed])
		quit(1)
		return
	var tiles: Array = Array(map.get_tiles())
	for tile in tiles:
		_by_cell[tile.grid_position] = tile
	_lay = LAYOUT.compute(tiles)
	_registry = REG.new()
	var size: Dictionary = map.get_tile_size()
	_registry.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in tiles:
		_registry.register_tile(tile)
	_registry.prepare_spatial_queries()
	_check(_registry.get_grid_topology() == "hex_axial_v1", "Schaukasten ist ein Sechseck-Raster")

	# Feldauswahl (nach Ring)
	var ground := func(cell: Vector2i, tile) -> bool:
		return _lay.kind_at(cell) == LAYOUT.K_NONE and bool(tile.walkable) and String(tile.object_type_id).is_empty() \
			and int(tile.height_level) == 0 and not TILE.is_explicit_ramp(tile)
	var west: Vector2i = _nearest(-13.0, 26.0, ground)
	var east: Vector2i = _nearest(16.5, 26.0, ground)
	# Randfeld des Hauptplateaus (Stufe 9) im Osten und Westen; Terrassen 6 und 4 im Osten
	var rim_east: Vector2i = _nearest(2.5, 24.0, func(cell: Vector2i, t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_EDGE and int(t.height_level) == 9)
	var rim_west: Vector2i = _nearest(-8.5, 24.0, func(cell: Vector2i, t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_EDGE and int(t.height_level) == 9)
	var t6_edge: Vector2i = _nearest(9.5, 24.0, func(cell: Vector2i, t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_EDGE and int(t.height_level) == 6)
	var t6_top: Vector2i = _nearest(6.0, 24.0, func(cell: Vector2i, t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_TOP and int(t.height_level) == 6)
	var t4_top: Vector2i = _nearest(11.5, 26.0, func(cell: Vector2i, t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_TOP and int(t.height_level) == 4)
	_check(int(_by_cell[t6_edge].height_level) == 6 and int(_by_cell[t6_top].height_level) == 6 and int(_by_cell[t4_top].height_level) == 4,
		"Terrassen-Pruefpunkte: Stufe 6 Randfeld %s / Oberseite %s, Stufe 4 Oberseite %s" % [str(t6_edge), str(t6_top), str(t4_top)])
	_terr = {"t6_edge": t6_edge, "t6_top": t6_top, "t4_top": t4_top}
	var top_a: Vector2i = _nearest(-4.0, 24.0, func(cell: Vector2i, _t) -> bool: return _lay.land_at(cell) == 1)
	var top_b: Vector2i = _nearest(6.0, 29.0, func(cell: Vector2i, _t) -> bool: return _lay.land_at(cell) == 1)
	var pad: Vector2i = HEX.round_axial(HEX.plane_to_axial(_uw_plane(PAD_UW.x, PAD_UW.y)))
	_check(_lay.kind_at(west) == LAYOUT.K_NONE and _lay.kind_at(east) == LAYOUT.K_NONE and _lay.kind_at(rim_east) == LAYOUT.K_EDGE and _lay.kind_at(top_a) == LAYOUT.K_TOP and _lay.kind_at(top_b) == LAYOUT.K_TOP and top_a != top_b,
		"Pruefpunkte gefunden: Boden West %s, Boden Ost %s, Randfeld %s / %s, Oberseite %s / %s" % [str(west), str(east), str(rim_east), str(rim_west), str(top_a), str(top_b)])
	_test_visibility(west, east, rim_east, rim_west, top_a, top_b)
	_test_navigation(pad, east, rim_east, top_a, top_b)
	_test_admission(top_a, rim_east)
	_test_landing()
	_registry.free()
	print("MASSIF_RULES passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------- 1. Sicht

func _los(reader, a: Vector2i, b: Vector2i) -> bool:
	return bool(reader.has_line_of_sight_between_points(_registry.grid_to_world(a), _registry.grid_to_world(b), -1.0, _registry))


func _test_visibility(west: Vector2i, east: Vector2i, rim_east: Vector2i, rim_west: Vector2i, top_a: Vector2i, top_b: Vector2i) -> void:
	var gd = LOS.new()
	if gd.has_method("set_native_visibility_enabled"):
		gd.set_native_visibility_enabled(false)
	var cpp = LOS.new()
	if cpp.has_method("set_native_visibility_enabled"):
		cpp.set_native_visibility_enabled(true)
	var cases := [
		["Boden West <-> Boden Ost quer durchs Massiv", west, east, false],
		["Boden Ost -> Figur innen oben (Landemitte)", east, top_a, false],
		["Figur innen oben -> Boden Ost", top_a, east, false],
		["Boden West -> Figur innen oben", west, top_b, false],
		["Boden Ost -> Figur auf dem Randfeld (Ost)", east, rim_east, true],
		["Randfeld (Ost) -> Boden Ost", rim_east, east, true],
		["Boden West -> Figur auf dem Randfeld (West)", west, rim_west, true],
		["Randfeld (West) -> Boden West", rim_west, west, true],
		["Boden Ost -> Randfeld West (gegenueber, Linie ueber die Oberseite und das Randfeld Ost)", east, rim_west, false],
		["Oberseite <-> Oberseite auf demselben Plateau (keine Sichtsperre oben)", top_a, top_b, true],
		["Oberseite -> Randfeld gegenueber", top_a, rim_east, true],
		["Oberseite -> Boden jenseits (Linie ueber das Randfeld)", top_b, west, false],
		# Terrassen: von der hoeheren Terrasse ueber die tiefere Kante frei, von unten nach oben innen gesperrt
		["Randfeld Hauptplateau (9) -> Terrasse 6 (ueber die Wandkante nach unten)", rim_east, _terr["t6_top"], true],
		["Terrasse 6 -> Randfeld Hauptplateau (9)", _terr["t6_top"], rim_east, true],
		["Terrasse 6 -> Oberseite innen (9): Randfeld sperrt", _terr["t6_top"], top_a, false],
		["Terrasse 4 -> Randfeld Terrasse 6", _terr["t4_top"], _terr["t6_edge"], true],
		["Terrasse 4 -> Oberseite Terrasse 6 innen: Randfeld sperrt", _terr["t4_top"], _terr["t6_top"], false],
		["Terrasse 4 -> Boden Ost", _terr["t4_top"], east, false],
	]
	for entry in cases:
		var a: Vector2i = entry[1]
		var b: Vector2i = entry[2]
		var expect: bool = entry[3]
		var got_gd := _los(gd, a, b)
		var got_cpp := _los(cpp, a, b)
		_check(got_gd == expect, "Sicht (GDScript): %s = %s" % [entry[0], "frei" if expect else "gesperrt"])
		_check(got_cpp == got_gd, "Sicht nativ = GDScript: %s" % entry[0])
	var cpp_audit: Dictionary = cpp.get_native_visibility_snapshot() if cpp.has_method("get_native_visibility_snapshot") else {}
	print("INFO sicht nativ: verfuegbar=%s native_calls=%s" % [str(ClassDB.class_exists("NativeVisibilityKernel")), str(cpp_audit.get("native_calls", "?"))])


# ---------------------------------------------------------------- 2. Wegsuche

func _test_navigation(pad: Vector2i, east: Vector2i, rim_east: Vector2i, top_a: Vector2i, top_b: Vector2i) -> void:
	var native_ok := ClassDB.class_exists("NativeNavigationKernel")
	print("INFO wegsuche nativ verfuegbar=%s" % str(native_ok))
	var gd_path = PATH.new()
	var native = NATIVE.new()
	var graph = GRAPH.new()
	var started := Time.get_ticks_msec()
	graph.build_from_registry(_registry, 8)
	print("INFO hpa-graph %.1f s" % (float(Time.get_ticks_msec() - started) / 1000.0))
	# Komponenten-Vergleich (A4): Ziel auf einer Insel wird ohne Suche als unerreichbar erkannt (Gegner stehen nicht ~37 s)
	var conn_started := Time.get_ticks_usec()
	var conn = CONNECTIVITY.for_registry(_registry)
	var conn_build_ms := float(Time.get_ticks_usec() - conn_started) / 1000.0
	print("INFO komponenten: gebaut in %.0f ms, %d Komponenten, unterstuetzt=%s" % [conn_build_ms, conn.component_count, str(conn.supported)])
	_check(conn.supported and conn.component_count >= 4, "Komponenten des Bodens berechnet (%d Komponenten, %.0f ms)" % [conn.component_count, conn_build_ms])
	var q_started := Time.get_ticks_usec()
	var island_results: Array = []
	for target in [top_a, rim_east, _terr["t6_top"], _terr["t4_top"]]:
		island_results.append(conn.connected(pad, target))
	var q_ms := float(Time.get_ticks_usec() - q_started) / 1000.0
	_check(island_results == [0, 0, 0, 0], "Boden -> Oberseite/Randfeld/Terrassen: verschiedene Komponente = unerreichbar %s (%.3f ms fuer 4 Abfragen, Grenze 50 ms)" % [str(island_results), q_ms])
	_check(q_ms < 50.0, "Komponenten-Abfrage Boden -> Oberseite unter 50 ms (%.3f ms)" % q_ms)
	_check(conn.connected(pad, east) == 1 and conn.connected(top_a, top_b) == 1 and conn.connected(top_a, _terr["t6_top"]) == 0 and conn.connected(_terr["t6_top"], _terr["t4_top"]) == 0,
		"Komponenten: Boden Pad -> Ost gleich, Oberseite -> Oberseite gleich, Terrasse -> Terrasse verschieden")
	# Boden -> Oberseite: kein Weg
	for target in [top_a, rim_east]:
		var t0 := Time.get_ticks_msec()
		var hpa_gd: Dictionary = HPA.new().find_path_with_status(pad, target, _registry, graph, {})
		var s_gd := float(Time.get_ticks_msec() - t0) / 1000.0
		# Status: der Boden hat Cluster im Graphen, das Ziel liegt in einem anderen Teil: "no_abstract_route" (kein Weg zwischen den Clustern);
		# "no_component" gilt fuer Felder ohne Graphknoten. Beides = kein Weg, kein Absturz.
		_check(Array(hpa_gd.get("path", [])).is_empty() and String(hpa_gd.get("status", "")) in ["no_component", "no_abstract_route"], "HPA (GDScript) Boden -> %s: kein Weg (Status %s, %.2f s)" % [str(target), String(hpa_gd.get("status", "?")), s_gd])
		t0 = Time.get_ticks_msec()
		var hpa_native: Dictionary = native.find_path_with_status(pad, target, _registry, graph, {})
		var s_n := float(Time.get_ticks_msec() - t0) / 1000.0
		_check(Array(hpa_native.get("path", [])).is_empty() and String(hpa_native.get("status", "")) == String(hpa_gd.get("status", "")), "HPA (%s) Boden -> %s: kein Weg, gleicher Status (%s, %.2f s)" % ["nativ" if native_ok else "Rueckfall", str(target), String(hpa_native.get("status", "?")), s_n])
		_check(s_gd < 15.0 and s_n < 5.0, "HPA ohne Weg schnell (GDScript %.2f s, nativ %.2f s)" % [s_gd, s_n])
	# Einfacher A* ohne Weg (durchsucht die ganze Bodenflaeche), ohne Absturz in begrenzter Zeit
	var t1 := Time.get_ticks_msec()
	var a_gd: Array = gd_path.find_path_with_options(pad, top_a, _registry, {})
	var a_gd_s := float(Time.get_ticks_msec() - t1) / 1000.0
	t1 = Time.get_ticks_msec()
	var a_native: Array = native.find_path_with_options(pad, top_a, _registry, {})
	var a_n_s := float(Time.get_ticks_msec() - t1) / 1000.0
	print("INFO a* ohne weg: gdscript %.2f s, nativ %.2f s" % [a_gd_s, a_n_s])
	_check(a_gd.is_empty() and a_native.is_empty(), "A* Boden -> Oberseite: kein Weg (GDScript %d, nativ %d Schritte)" % [a_gd.size(), a_native.size()])
	_check(a_gd_s < NO_PATH_SECONDS_MAX and a_n_s < NO_PATH_SECONDS_MAX, "A* ohne Weg in begrenzter Zeit (%.1f s / %.1f s)" % [a_gd_s, a_n_s])
	# Boden -> Boden (gegenueber) bleibt moeglich: der Boden ist ein Stueck
	var around_gd: Array = gd_path.find_path_with_options(pad, east, _registry, {})
	_check(not around_gd.is_empty() or pad == east, "Boden -> Boden (Pad -> Ost) bleibt begehbar (%d Schritte)" % around_gd.size())
	# Oberseite -> Oberseite: Weg vorhanden, bleibt oben
	var up_gd: Array = gd_path.find_path_with_options(rim_east, top_a, _registry, {})
	var up_native: Array = native.find_path_with_options(rim_east, top_a, _registry, {})
	_check(not up_gd.is_empty() and up_gd.size() > 3, "Randfeld -> Landemitte (GDScript): Weg mit %d Schritten" % up_gd.size())
	_check(up_native == up_gd, "Randfeld -> Landemitte nativ = GDScript (%d Schritte)" % up_native.size())
	var all_top := true
	for cell in up_gd:
		all_top = all_top and _lay.is_top_field(cell)
	_check(all_top, "Weg oben bleibt auf Randfeld/Oberseite")
	var top_gd: Array = gd_path.find_path_with_options(top_a, top_b, _registry, {})
	var top_native: Array = native.find_path_with_options(top_a, top_b, _registry, {})
	_check(not top_gd.is_empty() and top_native == top_gd, "Landemitte -> Landemitte: gleicher Weg nativ und GDScript (%d Schritte)" % top_gd.size())
	var hpa_up: Dictionary = native.find_path_with_status(top_a, top_b, _registry, graph, {})
	_check(String(hpa_up.get("status", "")) in ["hpa", "same_component"] and not Array(hpa_up.get("path", [])).is_empty(), "HPA Oberseite -> Oberseite hat einen Weg (Status %s)" % String(hpa_up.get("status", "?")))
	# Terrasse <-> Terrasse: kein Weg (jede Terrasse ist eine Insel), schnell, GDScript und nativ gleich
	for pair in [[top_a, _terr["t6_top"]], [_terr["t6_top"], _terr["t4_top"]], [_terr["t4_top"], top_a]]:
		var t2 := Time.get_ticks_msec()
		var tgd: Array = gd_path.find_path_with_options(pair[0], pair[1], _registry, {})
		var tn: Array = native.find_path_with_options(pair[0], pair[1], _registry, {})
		var hp: Dictionary = native.find_path_with_status(pair[0], pair[1], _registry, graph, {})
		_check(tgd.is_empty() and tn.is_empty() and Array(hp.get("path", [])).is_empty(), "Terrasse %s -> Terrasse %s: kein Weg (A* %d / %d Schritte, HPA %s, %.2f s)" % [str(pair[0]), str(pair[1]), tgd.size(), tn.size(), String(hp.get("status", "?")), float(Time.get_ticks_msec() - t2) / 1000.0])


# ---------------------------------------------------------------- 3. Aussteigen / Einsteigen

func _test_admission(top_a: Vector2i, rim_east: Vector2i) -> void:
	var ids := PackedStringArray(["u1", "u2", "u3", "u4", "u5", "u6", "u7"])
	var snapshot := {"units_by_id": {}, "occupant_by_grid": {}, "terrain_revision": int(_registry.get_revision())}
	var plan: Dictionary = ADMISSION.new().plan_group(ids, top_a, _registry, snapshot)
	var on_top := true
	var cells := {}
	for placement in plan.get("placements", []):
		var g: Vector2i = placement["grid"]
		cells[g] = true
		on_top = on_top and _lay.is_top_field(g)
	_check(bool(plan.get("ok", false)) and cells.size() == 7 and on_top, "Aussteigen oben: sieben Figuren auf der Landemitte, alle auf Randfeld/Oberseite (%d eindeutig)" % cells.size())
	# Gesperrte Krone: abgelehnt
	var crown: Vector2i = _nearest(12.0, 26.0, func(cell: Vector2i, _t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_CROWN)
	var refused: Dictionary = ADMISSION.new().plan_group(ids, crown, _registry, snapshot)
	_check(not bool(refused.get("ok", true)) and Array(refused.get("placements", [])).is_empty(), "Aussteigen auf der gesperrten Wandkrone abgelehnt (%s)" % String(refused.get("reason", "")))
	# Einsteigen oben: das Schiff steht auf der Landemitte; der Weg von einer Figur auf dem Randfeld zu jedem Rumpffeld (Mitte + 6 Nachbarn)
	# verlaeuft nur ueber freie Oberseitenfelder (die Entfernungspruefung selbst liegt im Controller, Schritt 4).
	var gd_path = PATH.new()
	var all_ok := true
	var hull: Array[Vector2i] = [top_a]
	hull.append_array(HEX.neighbors(top_a))
	for cell in hull:
		var path: Array = gd_path.find_path_with_options(rim_east, cell, _registry, {})
		var good := not path.is_empty()
		for step in path:
			good = good and _lay.is_top_field(step)
		all_ok = all_ok and good
	_check(all_ok, "Einsteigen oben: Weg vom Randfeld zu allen 7 Rumpffeldern nur ueber die Oberseite")


# ---------------------------------------------------------------- 4. Landepruefung

func _test_landing() -> void:
	var centers_ok := 0
	var centers := 0
	var ring56_ok := 0
	var foot := 0           # Oberseite am Fuss der Wand einer hoeheren Terrasse (Ring 4, grenzt an deren Krone)
	var foot_refused := 0
	var ring56 := 0
	var edge_refused := 0
	var edge := 0
	var crown_refused := 0
	var crown := 0
	var halde_refused := 0
	var halde := 0
	for cell: Vector2i in _lay.cells:
		var kind: int = _lay.kind_at(cell)
		var ring: int = _lay.ring_at(cell)
		var ok := bool(LANDING.validate(_registry, cell, []).get("ok", false))
		if kind == LAYOUT.K_TOP and ring >= LAYOUT.LAND_MIN_RING:
			centers += 1
			centers_ok += 1 if ok else 0
		elif kind == LAYOUT.K_TOP and ring >= 5:
			ring56 += 1
			ring56_ok += 1 if ok else 0
			if not ok and ring56 - ring56_ok <= 3:
				print("INFO landung abgelehnt ring=%d stufe=%d feld=%s grund=%s" % [ring, int(_by_cell[cell].height_level), str(cell), String(LANDING.validate(_registry, cell, []).get("reason", ""))])
		elif kind == LAYOUT.K_TOP:
			foot += 1
			foot_refused += 0 if ok else 1
		elif kind == LAYOUT.K_EDGE:
			edge += 1
			edge_refused += 0 if ok else 1
		elif kind == LAYOUT.K_CROWN:
			crown += 1
			crown_refused += 0 if ok else 1
		elif kind == LAYOUT.K_HALDE_OUT or kind == LAYOUT.K_HALDE_IN:
			halde += 1
			halde_refused += 0 if ok else 1
	_check(centers >= 24 and centers_ok == centers, "Landepruefung: alle %d Landemitten (Ring >= %d) ok (%d)" % [centers, LAYOUT.LAND_MIN_RING, centers_ok])
	_check(ring56 > 0 and ring56_ok == ring56, "Landepruefung: Ring 5/6 der Oberseite ok (%d von %d)" % [ring56_ok, ring56])
	_check(foot > 0 and foot_refused == foot, "Landepruefung: Fuss der Wand einer hoeheren Terrasse abgelehnt (Rumpf reicht an die Krone): %d von %d" % [foot_refused, foot])
	_check(edge > 0 and edge_refused == edge, "Landepruefung: Randfeld abgelehnt (Rumpf reicht auf die Krone): %d von %d" % [edge_refused, edge])
	_check(crown > 0 and crown_refused == crown, "Landepruefung: Wandkrone abgelehnt: %d von %d" % [crown_refused, crown])
	_check(halde > 0 and halde_refused == halde, "Landepruefung: Halde abgelehnt: %d von %d" % [halde_refused, halde])
	# Schiff belegt
	var some: Vector2i = _lay.land_cells[0]
	var occupied: Dictionary = LANDING.validate(_registry, some, [_registry.grid_to_world(some)])
	_check(not bool(occupied.get("ok", true)) and String(occupied.get("reason", "")) == "occupied", "Landepruefung: belegte Landemitte abgelehnt")
	# Rumpf aus Zellen (Schritt 0: bis 3 Felder von der Mitte): Landemitte samt Rumpf ok, Rumpf ueber den Rand abgelehnt
	var hull: Array = [some]
	hull.append_array(HEX.neighbors(some))
	_check(bool(LANDING.validate_cells(_registry, hull).get("ok", false)), "Rumpf (Mitte + 6 Nachbarn) auf der Landemitte ok")
	var over_edge: Array = [some]
	var rim: Vector2i = _nearest(12.0, 26.0, func(cell: Vector2i, _t) -> bool: return _lay.kind_at(cell) == LAYOUT.K_CROWN)
	over_edge.append(rim)
	_check(not bool(LANDING.validate_cells(_registry, over_edge).get("ok", true)), "Rumpf, der die Wandkrone beruehrt, abgelehnt")

extends SceneTree
## Paket A4 Schritt 3: Pruefer fuer die Terrassen-Massive der Satelliten-Karte (maps/satellite_crash_site.json). Kopflos, aendert nichts.
## 1. Einteilung (massif_layout.gd): Massive gefunden, Terrassenstufen nur 7/5/3 (seit der Klippenrevision, vorher 9/6/4), mehrere Massive mit Landeflaeche
##    (mindestens 4, vorher 8; >= 7 Felder mit Ring >= 7), Kulisse-Massive; Ringdaten stimmen (Halde/Krone/Kern gesperrt + sichtsperrend, Randfeld begehbar + Sichtsperre
##    + Deckung 25, Oberseite begehbar offen); kein Sperrfeld ausserhalb der Einteilung ohne Objekt.
## 2. Erreichbarkeit mit TILE.allows_step vom Landepad: genau die gemessenen 98 381 Felder (Stand 05.12.2026 nach der Klippenrevision; vorher 53 598), die Hochflaechen ab Stufe 4
##    (62 674 Felder, ueber Rampen) bleiben erreichbar, keine Massiv-Terrasse ist
##    vom Boden aus erreichbar, jede Terrasse ist eine Insel.
## 3. Marker (spawn, Ziel, Daten, Schiff, Haendler), Patrouillenpunkte und Landepad liegen nicht auf Massivfeldern und sind vom Pad aus erreichbar.
## 4. Komponenten-Vergleich (terrain_connectivity.gd) auf der echten Karte: Aufbauzeit, Boden -> Oberseite unter 50 ms.
## Ausgabe: SATELLITE_MASSIF passed=N failed=M
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const REG = preload("res://scripts/terrain/terrain_registry.gd")
const CONNECTIVITY = preload("res://scripts/terrain/terrain_connectivity.gd")
const MAP := "res://maps/satellite_crash_site.json"
## Gemessen am 05.12.2026 auf der Aschental-Karte (vorher mit tools/massive_setzen_a4.py: 53 598). Neu eichen, wenn die Karte geaendert wird.
const REACHABLE_AFTER := 98381
const HIGH_REACHED := 62674
## Terrassenstufen der Massive nach der Klippenrevision (Aschental-Umbau 04./05.12.2026): vorher 9/6/4, jetzt 7/5/3.
const MASSIF_LEVELS := [7, 5, 3]
const PAD_FELD := Vector2i(25, -22)

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		print("SATELLITE_MASSIF_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _xy(v) -> Vector2:
	if typeof(v) == TYPE_VECTOR2:
		return v
	if typeof(v) == TYPE_DICTIONARY:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	return Vector2.ZERO


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if not _check(map != null and not map.has_load_issue(), "Karte laedt"):
		print("SATELLITE_MASSIF passed=%d failed=%d" % [_passed, _failed])
		quit(1)
		return
	print("INFO karte geladen in %.1f s" % (float(Time.get_ticks_msec() - t0) / 1000.0))
	var tiles: Array = Array(map.get_tiles())
	var by_cell := {}
	for tile in tiles:
		by_cell[tile.grid_position] = tile
	var lay = LAYOUT.compute(tiles)
	print("INFO layout: %d Massive, %d Felder, %.0f ms" % [lay.massifs.size(), lay.cells.size(), lay.build_msec])
	var landing: Array = lay.landing_massifs()
	var kulisse: Array = lay.kulisse_massifs()
	var big_landing := 0
	var landing_centers := 0
	var level_bad := 0
	for m: Dictionary in lay.massifs:
		for lv in m["levels"]:
			if not int(lv) in MASSIF_LEVELS:
				level_bad += 1
		if not bool(m["kulisse"]):
			landing_centers += int(m["land_centers"])
	for m: Dictionary in landing:
		if int(m["top_level"]) == MASSIF_LEVELS[0]:
			big_landing += 1
	_check(lay.massifs.size() >= 15, "mindestens 15 Massive gefunden (%d)" % lay.massifs.size())
	_check(landing.size() >= 4, "mindestens 4 Massive mit Landeflaeche (%d; davon Hauptplateau %d: %d; Landemitten %d)" % [landing.size(), MASSIF_LEVELS[0], big_landing, landing_centers])
	_check(kulisse.size() >= 3, "Kulisse-Massive (ohne Landeflaeche): %d" % kulisse.size())
	_check(level_bad == 0, "Terrassenstufen der Massive nur 7, 5, 3 (abweichend %d)" % level_bad)
	# Ringdaten
	var bad := 0
	var kinds := {}
	for cell: Vector2i in lay.cells:
		var tile = by_cell[cell]
		var kind: int = lay.kind_at(cell)
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var has_object := not String(tile.object_type_id).is_empty()
		var ok := true
		match kind:
			LAYOUT.K_HALDE_OUT, LAYOUT.K_HALDE_IN, LAYOUT.K_CROWN, LAYOUT.K_CORE:
				ok = not bool(tile.walkable) and bool(tile.blocks_los) and not has_object
			LAYOUT.K_EDGE:
				ok = has_object or (bool(tile.walkable) and bool(tile.blocks_los) and int(tile.cover_value) == 25 and int(tile.height_level) in MASSIF_LEVELS)
			LAYOUT.K_TOP:
				ok = has_object or (bool(tile.walkable) and not bool(tile.blocks_los) and int(tile.cover_value) == 0 and int(tile.height_level) in MASSIF_LEVELS)
		if not ok:
			bad += 1
			if bad <= 5:
				print("INFO ring abweichend %s kind=%d stufe=%d begehbar=%s sicht=%s deckung=%d" % [str(cell), kind, int(tile.height_level), str(tile.walkable), str(tile.blocks_los), int(tile.cover_value)])
	_check(bad == 0, "Ringdaten stimmen: Halde/Krone/Kern gesperrt + sichtsperrend, Randfeld begehbar + Sichtsperre + Deckung 25, Oberseite offen (abweichend %d von %d; Arten %s)" % [bad, lay.cells.size(), str(kinds)])
	var stray := 0
	for tile in tiles:
		if not bool(tile.walkable) and bool(tile.blocks_los) and String(tile.object_type_id).is_empty() and String(tile.surface_type) != "road" and int(tile.height_level) >= 1 and lay.kind_at(tile.grid_position) == LAYOUT.K_NONE:
			stray += 1
	_check(stray == 0, "kein Sperrfeld ohne Objekt ausserhalb der Massive (%d)" % stray)

	# Erreichbarkeit vom Landepad
	# Seit 05.12.2026 (Aschental-Umbau) ist der Marker spawn_alpha das Landefeld 01 (25, -22); das alte Pad (7, 11) liegt nicht mehr dort.
	var pad := PAD_FELD
	var pads: Array = Dictionary(map.get_singleplayer_site()).get("landing_pads", []) if map.has_method("get_singleplayer_site") else []
	if not pads.is_empty():
		var g: Array = pads[0].get("grid", [PAD_FELD.x, PAD_FELD.y])
		pad = Vector2i(int(g[0]), int(g[1]))
	var seen := {pad: true}
	var queue: Array[Vector2i] = [pad]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in HEX.DIRECTIONS:
			var n: Vector2i = c + d
			if seen.has(n) or not by_cell.has(n):
				continue
			if TILE.allows_step(by_cell[c], by_cell[n]):
				seen[n] = true
				queue.append(n)
	_check(seen.size() == REACHABLE_AFTER, "vom Landepad erreichbar: %d Felder (Soll %d; mit den Rampen der Klippenrevision, vorher 53 598)" % [seen.size(), REACHABLE_AFTER])
	var high_reached := 0
	var massif_reached := 0
	for c in seen.keys():
		if int(by_cell[c].height_level) >= 4:
			high_reached += 1
		if lay.kind_at(c) != LAYOUT.K_NONE:
			massif_reached += 1
	# Seit der Klippenrevision (Aschental-Umbau 04./05.12.2026) liegt das Landefeld selbst auf Stufe 4 und die Rampen erschliessen grosse Hochflaechen:
	# 62 674 Felder ab Stufe 4 (vorher 988 ueber die Aufgaenge Nr. 1 und 5). Massivfelder bleiben davon ausgenommen (naechste Pruefung).
	_check(high_reached == HIGH_REACHED, "bespielbare Hochflaechen bleiben erreichbar (Felder ab Stufe 4: %d, Soll %d)" % [high_reached, HIGH_REACHED])
	_check(massif_reached == 0, "keine Massivfeld (Halde, Krone, Randfeld, Oberseite) ist vom Boden aus erreichbar (%d)" % massif_reached)
	# jede Terrasse eine Insel
	var island_of := {}
	var islands := 0
	var island_mixed := 0
	for cell: Vector2i in lay.cells:
		if not lay.is_top_field(cell) or island_of.has(cell) or not bool(by_cell[cell].walkable):
			continue
		var lv := int(by_cell[cell].height_level)
		var q2: Array[Vector2i] = [cell]
		island_of[cell] = islands
		var h2 := 0
		while h2 < q2.size():
			var c2: Vector2i = q2[h2]
			h2 += 1
			if int(by_cell[c2].height_level) != lv:
				island_mixed += 1
			for d in HEX.DIRECTIONS:
				var n2: Vector2i = c2 + d
				if island_of.has(n2) or not by_cell.has(n2) or not TILE.allows_step(by_cell[c2], by_cell[n2]):
					continue
				island_of[n2] = islands
				q2.append(n2)
		islands += 1
	_check(islands >= 20 and island_mixed == 0, "Terrassen sind getrennte Inseln: %d Inseln, gemischte Stufen %d" % [islands, island_mixed])

	# Marker, Patrouille, Pad
	var registry: Node = REG.new()
	var size: Dictionary = map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in tiles:
		registry.register_tile(tile)
	var points := {"landepad": pad}
	var markers: Dictionary = map.get_markers() if map.has_method("get_markers") else {}
	for name in markers.keys():
		points["marker " + String(name)] = registry.world_to_grid(_xy(markers[name]))
	var patrol: Dictionary = map.get_patrol_paths() if map.has_method("get_patrol_paths") else {}
	for name in patrol.keys():
		var idx := 0
		for p in patrol[name]:
			points["patrouille %s %d" % [String(name), idx]] = registry.world_to_grid(_xy(p))
			idx += 1
	var point_bad := 0
	for name in points.keys():
		var c: Vector2i = points[name]
		if lay.kind_at(c) != LAYOUT.K_NONE or not seen.has(c):
			point_bad += 1
			print("INFO punkt abweichend %s %s art=%d erreichbar=%s" % [String(name), str(c), lay.kind_at(c), str(seen.has(c))])
	_check(points.size() >= 10 and point_bad == 0, "Marker, Patrouillenpunkte und Landepad (%d Punkte) liegen nicht auf Massivfeldern und sind vom Pad erreichbar (abweichend %d)" % [points.size(), point_bad])

	# Komponenten-Vergleich auf der echten Karte
	var c0 := Time.get_ticks_msec()
	var conn = CONNECTIVITY.for_registry(registry)
	var conn_ms := Time.get_ticks_msec() - c0
	print("INFO komponenten: %d Komponenten, Aufbau %d ms (131 072 Felder)" % [conn.component_count, conn_ms])
	_check(conn.supported and conn.component_count >= 20 and conn_ms < 5000, "Komponenten der Satelliten-Karte (%d, %d ms, Grenze 5000 ms)" % [conn.component_count, conn_ms])
	var q0 := Time.get_ticks_usec()
	var island_ok := 0
	var asked := 0
	for cell: Vector2i in lay.land_cells:
		asked += 1
		island_ok += 1 if conn.connected(pad, cell) == 0 else 0
		if asked >= 200:
			break
	var q_ms := float(Time.get_ticks_usec() - q0) / 1000.0
	_check(asked > 0 and island_ok == asked and q_ms < 50.0, "Boden -> Landemitten: %d von %d als unerreichbar erkannt, %.2f ms (Grenze 50 ms)" % [island_ok, asked, q_ms])
	_check(conn.connected(pad, pad + Vector2i(1, 0)) in [1, -1], "Nachbarfeld des Pads nicht als getrennt gemeldet")
	registry.free()
	print("SATELLITE_MASSIF passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

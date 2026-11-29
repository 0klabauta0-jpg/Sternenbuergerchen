extends SceneTree
## Paket A1/A4 (Schaukasten): Hoehenpruefer fuer maps/schaukasten_gelaende.json. Kopflos, aendert nichts.
## Ergaenzt landscape_height_verifier NICHT (der prueft Satellit und Windbruch), sondern prueft nur den Schaukasten:
## 1. Karte laedt, explicit_hex_ramps_v1, Hoehenschritt 0,75, Kern 48 x 36 (Bildraum u 0..48, w 0..36), Massiv/Kulisse/Hoehe laut Kartenangaben.
## 2. Kanten der Landschaft = TILE.allows_step fuer alle Kanten im Kern.
## 3. Feste Regel (hoehe in der Feldmitte und auf Ringen 0,1 / 0,2 genau Standhoehe) fuer ALLE begehbaren Felder: Kern (Boden, Pfad,
##    Strasse, Pad, bespielbare Hoehe, Rampenfelder) UND Randfeld/Oberseite des Massivs (A4: Feldmitte = T * Hoehenschritt).
## 4. Aufgang begehbar: vom Landepad ueber die Aufgangsfelder auf die Hoehe; kein Massivfeld (Halde, Wandkrone, Randfeld, Oberseite) und
##    kein Kulissefeld ist vom Boden aus erreichbar (Boden -> Oberseite kein Weg); die Oberseite haengt in sich zusammen.
## 5. Massiv (A4, Entwurf A): massif_layout.gd findet das Massiv samt Oberseite und Landeflaeche und das Kulisse-Massiv; Ringe 1..3 gesperrt
##    (Halde aussen/innen, Wandkrone), Ring 4 Randfeld (begehbar, Sichtsperre, Deckung 25), ab Ring 5 Oberseite (begehbar, ohne Sichtsperre);
##    Haldenhoehen und Wandkrone T - 1 stehen in den Daten; Wandkanten zum Boden; Wandkrone buendig (kein Hoehensprung zum Randfeld);
##    Plateau mindestens 2,7 hoch; auf Landeflaechen Abweichung von der Standhoehe klein (Plattenversatz hoechstens 0,05).
## 6. Einteilung gecacht je Registry-Revision.
## Ausgabe: SCHAUKASTEN_HOEHE passed=N failed=M
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const MAP := "res://maps/schaukasten_gelaende.json"
const TOL := 0.000001
const S2 := 1.4142135623730951
const PAD_UW := Vector2(21.5, 17.5)
## Auf Landeflaechen darf die gezeichnete Hoehe hoechstens so weit von der Standhoehe abweichen (Plattenversatz <= 0,05 plus kleines Restrelief).
const LAND_DEVIATION_MAX := 0.06

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("SCHAUKASTEN_HOEHE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _uw(cell: Vector2i) -> Vector2:
	var p: Vector2 = HEX.axial_to_plane(Vector2(cell))
	return Vector2((p.x - p.y) / S2, (p.x + p.y) / S2)


func _in_rect(uw: Vector2, rect: Array) -> bool:
	return uw.x >= float(rect[0]) and uw.x < float(rect[1]) and uw.y >= float(rect[2]) and uw.y < float(rect[3])


func _in_core(uw: Vector2) -> bool:
	return uw.x >= 0.0 and uw.x < 48.0 and uw.y >= 0.0 and uw.y < 36.0


func _run() -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if not _check(map != null and not map.has_load_issue(), "Karte laedt"):
		print("SCHAUKASTEN_HOEHE passed=%d failed=%d" % [_passed, _failed])
		quit(1)
		return
	var step: float = float(map.get_regional_height_step())
	_check(is_equal_approx(step, 0.75), "Hoehenschritt 0,75 (%.3f)" % step)
	_check(map.get_terrain_height_rules() == "explicit_hex_ramps_v1", "Regeln explicit_hex_ramps_v1")
	_check(is_equal_approx(FIELD.MASSIF_SCALE, 1.0), "Massiv wird in echter Hoehe gezeichnet (MASSIF_SCALE %.2f)" % FIELD.MASSIF_SCALE)
	var meta: Dictionary = Dictionary(map.get_place_presentation().get("schaukasten", {}))
	var massiv_rect: Array = meta.get("massiv", [])
	var hoehe_rect: Array = meta.get("hoehe", [])
	var kulisse_rect: Array = meta.get("kulisse", [])
	if not _check(massiv_rect.size() == 4 and hoehe_rect.size() == 4 and kulisse_rect.size() == 4, "Kartenangaben massiv/hoehe/kulisse vorhanden"):
		quit(1)
		return
	var massiv_t := int(meta.get("massiv_stufe", 0))
	var kulisse_t := int(meta.get("kulisse_stufe", 0))
	_check(massiv_t == 9 and kulisse_t == 6, "Hauptstufen laut Karte 9 (Massiv) / 6 (Kulisse) - Bjoern 29.11. 13:35 (%d / %d)" % [massiv_t, kulisse_t])
	var tiles: Array = Array(map.get_tiles())
	var by_cell := {}
	var core: Array = []
	var massiv: Array = []
	var kulisse: Array = []
	var hill: Array = []
	var ramps: Array = []
	for tile in tiles:
		var cell: Vector2i = tile.grid_position
		by_cell[cell] = tile
		var uw := _uw(cell)
		if _in_rect(uw, massiv_rect):
			massiv.append(tile)
		elif _in_rect(uw, kulisse_rect):
			kulisse.append(tile)
		if not _in_core(uw):
			continue
		core.append(tile)
		if not _in_rect(uw, massiv_rect) and not _in_rect(uw, kulisse_rect) and _in_rect(uw, hoehe_rect):
			hill.append(tile)
		if TILE.is_explicit_ramp(tile):
			ramps.append(tile)
	print("INFO felder=%d kern=%d massiv=%d kulisse=%d hoehe=%d rampenfelder=%d" % [tiles.size(), core.size(), massiv.size(), kulisse.size(), hill.size(), ramps.size()])
	_check(core.size() > 1900 and core.size() < 2100, "Kern hat etwa 48 x 36 Felder (%d)" % core.size())
	# A4c: Terrassen-Massiv, Fussabdruck 27 x 20,5 im Bildraum, Kulisse-Massiv etwa 10 x 10.
	_check(massiv.size() >= 600 and massiv.size() <= 700, "Terrassen-Massiv: Fussabdruck etwa 27 x 20 Felder (%d)" % massiv.size())
	_check(kulisse.size() >= 90 and kulisse.size() <= 140, "Kulisse-Massiv etwa 10 x 10 Felder (%d)" % kulisse.size())
	_check(hill.size() >= 55 and hill.size() <= 75, "Hoehe etwa 9 x 6 Felder (%d)" % hill.size())

	var field = FIELD.new()
	field.configure(tiles, step, 1.0, {}, String(map.get_map_name()))
	var lay = field.massif_layout()

	# 2. Kanten im Kern
	var edge_checked := 0
	var edge_bad := 0
	for tile in core:
		var cell: Vector2i = tile.grid_position
		for d in [0, 1, 5]:
			var other = by_cell.get(cell + HEX.DIRECTIONS[d])
			if other == null:
				continue
			edge_checked += 1
			if field.edge_passable(cell, d) != TILE.allows_step(tile, other):
				edge_bad += 1
				if edge_bad <= 5:
					print("INFO kante abweichend %s d=%d" % [str(cell), d])
	_check(edge_checked > 0 and edge_bad == 0, "Kanten wie TILE.allows_step (%d Kanten, abweichend %d)" % [edge_checked, edge_bad])

	# 5a. Einteilung (massif_layout.gd) findet Massiv, Oberseite, Landeflaeche und Kulisse
	var mid_cell: Vector2i = Vector2i.ZERO
	var best_ring := -1
	for tile in massiv:
		if lay.ring_at(tile.grid_position) > best_ring:
			best_ring = lay.ring_at(tile.grid_position)
			mid_cell = tile.grid_position
	var mid: int = lay.massif_at(mid_cell)
	var m: Dictionary = lay.massifs[mid] if mid >= 0 else {}
	_check(mid >= 0 and int(m["top_level"]) == massiv_t, "Massiv erkannt, Hauptplateau Stufe %d" % (int(m["top_level"]) if mid >= 0 else -1))
	_check(mid >= 0 and Array(m["levels"]) == [9, 6, 4], "Terrassen des Massivs: Stufen %s (soll [9, 6, 4])" % str(m.get("levels", [])))
	var in_massif_expected := 0
	for tile in massiv:
		if not bool(tile.walkable) or int(tile.height_level) >= 2:
			in_massif_expected += 1
	_check(mid >= 0 and int(m["field_count"]) == in_massif_expected, "Massiv: alle %d Sperr- und Terrassenfelder zusammengefasst (%d; Sockel Stufe 1 gehoert nicht dazu)" % [in_massif_expected, int(m.get("field_count", 0))])
	var land_max := 0
	if mid >= 0:
		for a in m["land_areas"]:
			land_max = maxi(land_max, int(a))
	_check(mid >= 0 and not bool(m["kulisse"]) and land_max >= LAYOUT.LAND_MIN_FIELDS, "Massiv hat eine Landeflaeche mit %d Landemitten (mindestens %d bei Ring >= %d)" % [land_max, LAYOUT.LAND_MIN_FIELDS, LAYOUT.LAND_MIN_RING])
	var kcell: Vector2i = kulisse[0].grid_position
	for tile in kulisse:
		if lay.kind_at(tile.grid_position) != LAYOUT.K_NONE:
			kcell = tile.grid_position
			break
	var kid: int = lay.massif_at(kcell)
	_check(kid >= 0 and bool(lay.massifs[kid]["kulisse"]) and int(lay.massifs[kid]["top_level"]) <= kulisse_t,
		"Kulisse-Massiv erkannt (Hauptstufe hoechstens 6, %d Felder, keine Landeflaeche)" % kulisse.size())
	_check(lay.landing_massifs().size() >= 1, "Massive mit Landeflaeche: das Schaukasten-Massiv und grosse Umland-Massive (%d)" % lay.landing_massifs().size())
	_check(lay.kulisse_massifs().size() >= 2, "Kulisse-Massive: Kulisse und Umland (%d)" % lay.kulisse_massifs().size())
	var ring_bad := 0
	var walk_ring3 := 0
	var rings_seen := {}
	for tile in massiv + kulisse:
		var cell: Vector2i = tile.grid_position
		var kind: int = lay.kind_at(cell)
		var ring: int = lay.ring_at(cell)
		var level := int(tile.height_level)
		if kind == LAYOUT.K_NONE:
			# Sockel (Stufe 1): begehbar, ohne Sperre, gehoert nicht zum Massiv der Einteilung.
			if not (bool(tile.walkable) and level == 1):
				ring_bad += 1
				print("INFO sockel abweichend %s stufe=%d begehbar=%s" % [str(cell), level, str(tile.walkable)])
			continue
		var ok := false
		# Terrassenstufe: Krone T - 1 (gezeichnet T), Halde nach halde_level(T), Randfeld/Oberseite = T (Stufen 9, 6, 4 im Massiv).
		match kind:
			LAYOUT.K_HALDE_OUT:
				# Halde zum Boden (Stufe 1..2) und Kulisse-Terrassen ueber dem Sockel (zu schmal fuer Randfeld: ganz gesperrt, Stufe 4/6)
				ok = ring == 1 and level >= 1 and level <= 6 and not tile.walkable and tile.blocks_los
			LAYOUT.K_HALDE_IN:
				ok = ring == 2 and level >= 1 and level <= 6 and not tile.walkable and tile.blocks_los
			LAYOUT.K_CROWN:
				ok = ring == 3 and level == int(round(lay.flush_level_at(cell))) - 1 and level in [8, 5, 3] and not tile.walkable and tile.blocks_los
			LAYOUT.K_CORE:
				ok = ring == 4 and not tile.walkable and tile.blocks_los
			LAYOUT.K_EDGE:
				ok = ring == 4 and level in [9, 6, 4] and tile.walkable and tile.blocks_los and int(tile.cover_value) == 25
			LAYOUT.K_TOP:
				ok = ring >= 4 and level in [9, 6, 4] and tile.walkable and not tile.blocks_los and int(tile.cover_value) == 0
		if kind >= LAYOUT.K_HALDE_OUT and kind <= LAYOUT.K_CROWN and tile.walkable:
			walk_ring3 += 1
		if not ok:
			ring_bad += 1
			if ring_bad <= 5:
				print("INFO ring abweichend %s kind=%d ring=%d stufe=%d begehbar=%s sicht=%s deckung=%d" % [str(cell), kind, ring, level, str(tile.walkable), str(tile.blocks_los), int(tile.cover_value)])
		rings_seen[kind] = int(rings_seen.get(kind, 0)) + 1
	_check(ring_bad == 0, "Ringe je Terrasse: Halde %d/%d, Wandkrone T-1, Randfeld (begehbar, Sichtsperre, Deckung 25), Oberseite (begehbar, offen) - abweichend %d" % [
		int(rings_seen.get(LAYOUT.K_HALDE_OUT, 0)), int(rings_seen.get(LAYOUT.K_HALDE_IN, 0)), ring_bad])
	_check(walk_ring3 == 0, "Halde und Wandkrone nicht begehbar (begehbar: %d)" % walk_ring3)
	_check(int(rings_seen.get(LAYOUT.K_EDGE, 0)) > 40 and int(rings_seen.get(LAYOUT.K_TOP, 0)) > 100, "Randfeld %d, Oberseite %d Felder" % [int(rings_seen.get(LAYOUT.K_EDGE, 0)), int(rings_seen.get(LAYOUT.K_TOP, 0))])
	var walkable_massiv := 0
	var walkable_not_top := 0
	var sockel_walkable := 0
	for tile in massiv:
		if bool(tile.walkable) and int(tile.height_level) >= 2:
			walkable_massiv += 1
			if not lay.is_top_field(tile.grid_position):
				walkable_not_top += 1
		elif bool(tile.walkable):
			sockel_walkable += 1
	_check(walkable_massiv > 150 and walkable_not_top == 0, "alle %d begehbaren Terrassenfelder sind Randfeld/Oberseite" % walkable_massiv)
	_check(sockel_walkable > 50, "Sockel (Stufe 1) bleibt begehbar: %d Felder" % sockel_walkable)
	var top_exact := 0
	for tile in massiv:
		if lay.is_top_field(tile.grid_position):
			top_exact += 1 if is_equal_approx(field.stand_height_of(tile.grid_position), float(tile.height_level) * step) else 0
	_check(top_exact == walkable_massiv, "Standhoehe der Terrassen = Stufe * Hoehenschritt (%d von %d)" % [top_exact, walkable_massiv])

	# 3. Feste Regel fuer alle begehbaren Felder (Kern und Oberseite des Massivs)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for radius in [0.1, 0.2]:
		for k in range(6):
			var angle := deg_to_rad(15.0 + 60.0 * float(k))
			offsets.append(Vector2(cos(angle), sin(angle)) * radius * 0.9999)
	var rule_fields := 0
	var rule_points := 0
	var rule_bad := 0
	var worst := 0.0
	var out := PackedFloat32Array()
	out.resize(7)
	var by_chunk := {}
	var rule_tiles: Array = []
	for tile in core:
		if bool(tile.walkable):
			rule_tiles.append(tile)
	for tile in massiv:
		if bool(tile.walkable) and not _in_core(_uw(tile.grid_position)):
			rule_tiles.append(tile)
	for tile in rule_tiles:
		var chunk: Vector2i = FIELD.chunk_of_cell(tile.grid_position)
		if not by_chunk.has(chunk):
			by_chunk[chunk] = []
		by_chunk[chunk].append(tile)
	for chunk: Vector2i in by_chunk.keys():
		var rg = field.region(chunk)
		for tile in by_chunk[chunk]:
			rule_fields += 1
			var center: Vector2 = HEX.axial_to_plane(Vector2(tile.grid_position))
			var exact: float = TILE.stand_height(tile) * step
			for offset: Vector2 in offsets:
				var p: Vector2 = center + offset
				field.eval_in(rg, p.x, p.y, out)
				rule_points += 1
				var diff := absf(out[0] - exact)
				if diff > TOL:
					rule_bad += 1
					worst = maxf(worst, diff)
					if rule_bad <= 5:
						print("INFO regel verletzt %s h=%.6f soll=%.6f" % [str(tile.grid_position), out[0], exact])
	_check(rule_points > 0 and rule_bad == 0, "feste Regel an %d Punkten von %d begehbaren Feldern, auch auf der Oberseite (verletzt %d, groesste Abweichung %.6f)" % [rule_points, rule_fields, rule_bad, worst])

	# 5b. Landeflaechen: kleine Abweichung von der Standhoehe auch zwischen den Feldmitten
	var land_fields := 0
	var land_points := 0
	var land_worst := 0.0
	var land_worst_mitte := 0.0
	var land_worst_info := ""
	var land_sum := 0.0
	var wide: Array[Vector2] = []
	for radius in [0.25, 0.35, 0.45]:
		for k in range(6):
			var angle := deg_to_rad(30.0 * float(k) + 5.0 * radius * 10.0)
			wide.append(Vector2(cos(angle), sin(angle)) * radius)
	for tile in massiv:
		var cell: Vector2i = tile.grid_position
		# Landeflaeche = Landemitten (Ring >= 7) und Rumpfrand, soweit er nicht an Randfeld/Wandkrone liegt (Ring >= 5).
		if lay.land_at(cell) == 0 or lay.ring_at(cell) < 5:
			continue
		land_fields += 1
		var chunk: Vector2i = FIELD.chunk_of_cell(cell)
		var rg = field.region(chunk)
		var center: Vector2 = HEX.axial_to_plane(Vector2(cell))
		var exact: float = TILE.stand_height(tile) * step
		for offset: Vector2 in wide:
			var p: Vector2 = center + offset
			var pchunk: Vector2i = field.chunk_of_plane(p.x, p.y)
			field.eval_in(field.region(pchunk), p.x, p.y, out)
			land_points += 1
			var diff := absf(out[0] - exact)
			if diff > land_worst:
				land_worst = diff
				land_worst_info = "feld %s ring %d land %d offset %s" % [str(cell), lay.ring_at(cell), lay.land_at(cell), str(offset)]
			land_sum += diff
			if lay.land_at(cell) == 1:
				land_worst_mitte = maxf(land_worst_mitte, diff)
	print("INFO landeflaeche schlechteste Stelle: ", land_worst_info)
	print("INFO landeflaeche felder=%d punkte=%d groesste_abweichung=%.4f (nur Landemitten %.4f) mittel=%.4f" % [land_fields, land_points, land_worst, land_worst_mitte, land_sum / maxf(float(land_points), 1.0)])
	_check(land_worst_mitte <= 0.05, "Landemitten: Plattenversatz und Relief hoechstens 0,05 (gemessen %.4f)" % land_worst_mitte)
	_check(land_fields >= 50 and land_worst <= LAND_DEVIATION_MAX, "Landeflaeche %d Felder: Hoehe weicht hoechstens %.2f von der Standhoehe ab (gemessen %.4f)" % [land_fields, LAND_DEVIATION_MAX, land_worst])

	# 4. Aufgang und Erreichbarkeit mit TILE.allows_step
	var start := HEX.round_axial(HEX.plane_to_axial(Vector2((PAD_UW.x + PAD_UW.y) / S2, (PAD_UW.y - PAD_UW.x) / S2)))
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in HEX.DIRECTIONS:
			var n: Vector2i = c + d
			if seen.has(n) or not by_cell.has(n):
				continue
			if TILE.allows_step(by_cell[c], by_cell[n]):
				seen[n] = true
				queue.append(n)
	var hill_top := 0
	var hill_top_reached := 0
	for tile in hill:
		if bool(tile.walkable) and int(tile.height_level) == 2 and not TILE.is_explicit_ramp(tile):
			hill_top += 1
			if seen.has(Vector2i(tile.grid_position)):
				hill_top_reached += 1
	_check(hill_top > 40 and hill_top_reached == hill_top, "Hoehe: alle begehbaren Felder oben erreichbar (%d von %d)" % [hill_top_reached, hill_top])
	var ramp_ok := 0
	for tile in ramps:
		if seen.has(Vector2i(tile.grid_position)):
			ramp_ok += 1
	_check(ramps.size() == 6 and ramp_ok == ramps.size(), "alle %d Rampenfelder des Aufgangs begehbar (erreicht %d)" % [ramps.size(), ramp_ok])
	var massiv_reached := 0
	for tile in massiv + kulisse:
		if seen.has(Vector2i(tile.grid_position)):
			massiv_reached += 1
	_check(massiv_reached == 0, "Boden -> Massiv/Oberseite/Kulisse: kein Weg (%d Felder erreicht)" % massiv_reached)
	# Ohne die Rampenfelder ist die Hoehe nicht erreichbar (nur ueber den Aufgang)
	var no_ramp_seen := {start: true}
	var q2: Array[Vector2i] = [start]
	while not q2.is_empty():
		var c2: Vector2i = q2.pop_front()
		for d in HEX.DIRECTIONS:
			var n2: Vector2i = c2 + d
			if no_ramp_seen.has(n2) or not by_cell.has(n2) or TILE.is_explicit_ramp(by_cell[n2]):
				continue
			if TILE.allows_step(by_cell[c2], by_cell[n2]):
				no_ramp_seen[n2] = true
				q2.append(n2)
	var top_without := 0
	for tile in hill:
		if bool(tile.walkable) and int(tile.height_level) == 2 and no_ramp_seen.has(Vector2i(tile.grid_position)):
			top_without += 1
	_check(top_without == 0, "Hoehe nur ueber die Rampenfelder erreichbar (ohne sie erreichbar: %d)" % top_without)
	# Jede Terrasse (Stufe 9, 6, 4) ist eine eigene Insel: begehbar in sich, kein Weg zu einer anderen Terrasse und kein Weg hinaus.
	var island_of := {}
	var islands: Array = []
	for tile in massiv:
		var c0: Vector2i = tile.grid_position
		if not bool(tile.walkable) or int(tile.height_level) < 2 or island_of.has(c0):
			continue
		var members: Array[Vector2i] = [c0]
		island_of[c0] = islands.size()
		var q3: Array[Vector2i] = [c0]
		while not q3.is_empty():
			var c3: Vector2i = q3.pop_front()
			for d in HEX.DIRECTIONS:
				var n3: Vector2i = c3 + d
				if island_of.has(n3) or not by_cell.has(n3):
					continue
				if TILE.allows_step(by_cell[c3], by_cell[n3]):
					island_of[n3] = islands.size()
					members.append(n3)
					q3.append(n3)
		islands.append(members)
	var island_levels := {}
	var island_mixed := 0
	var island_leak := 0
	for members: Array in islands:
		var lv := int(by_cell[members[0]].height_level)
		island_levels[lv] = int(island_levels.get(lv, 0)) + 1
		for c in members:
			if int(by_cell[c].height_level) != lv:
				island_mixed += 1
			if not _in_rect(_uw(c), massiv_rect):
				island_leak += 1
	_check(island_mixed == 0 and island_leak == 0 and island_levels.has(9) and island_levels.has(6) and island_levels.has(4),
		"Terrassen sind getrennte Inseln (Stufe -> Inseln %s; gemischt %d, hinaus %d): Terrasse <-> Terrasse kein Weg" % [str(island_levels), island_mixed, island_leak])

	# 5c. Massiv: Wandkanten, Wandkrone buendig, Plateauhoehe
	var wall_edges := 0
	var wall_open := 0
	var flush_edges := 0
	var flush_walls := 0
	var plateau_low := 0
	var crown_low := 0
	var crown_checked := 0
	var crown_depth_max := 0.0
	for tile in massiv + kulisse:
		var cell: Vector2i = tile.grid_position
		var kind: int = lay.kind_at(cell)
		for d in range(6):
			var n: Vector2i = cell + HEX.DIRECTIONS[d]
			var other = by_cell.get(n)
			if other == null or int(other.height_level) == int(tile.height_level):
				continue
			var nkind: int = lay.kind_at(n)
			if kind == LAYOUT.K_CROWN and nkind == LAYOUT.K_EDGE and is_equal_approx(lay.flush_level_at(cell), float(other.height_level)):
				# Wandkrone (Daten T - 1) und Randfeld der EIGENEN Terrasse (T) sind gezeichnet gleich hoch: keine Wandkante, buendig.
				flush_edges += 1
				if field.is_wall_edge(cell, d):
					flush_walls += 1
				continue
			if kind == LAYOUT.K_EDGE and nkind == LAYOUT.K_CROWN and is_equal_approx(lay.flush_level_at(n), float(tile.height_level)):
				continue
			wall_edges += 1
			if not field.is_wall_edge(cell, d):
				wall_open += 1
		var center: Vector2 = HEX.axial_to_plane(Vector2(cell))
		if kind == LAYOUT.K_TOP or kind == LAYOUT.K_EDGE:
			if field.height_at(center.x, center.y) < 2.7:
				plateau_low += 1
		if kind == LAYOUT.K_CROWN:
			crown_checked += 1
			# Wandkrone: Feldmitte hoechstens 0,35 unter der Oberseite (Kante und Versatz laufen bis etwa 0,5 Felder ins Feld).
			if lay.flush_level_at(cell) > 0.0:
				var depth: float = lay.flush_level_at(cell) * step - field.height_at(center.x, center.y)
				crown_depth_max = maxf(crown_depth_max, depth)
				if depth > 0.35:
					crown_low += 1
	print("INFO wandkrone felder=%d tiefste_feldmitte_unter_T=%.3f" % [crown_checked, crown_depth_max])
	_check(wall_edges > 20 and wall_open == 0, "Massiv: alle %d Kanten zum Boden und zur Halde sind Wandkanten (offen %d)" % [wall_edges, wall_open])
	_check(flush_edges > 20 and flush_walls == 0, "Wandkrone buendig zum Randfeld: %d Kanten ohne Wand (Wand %d)" % [flush_edges, flush_walls])
	_check(plateau_low == 0, "Oberseite: mindestens 2,7 hoch (zu niedrig: %d)" % plateau_low)
	_check(crown_checked > 20 and crown_low == 0, "Wandkrone liegt auf T (Feldmitte nicht tiefer als 0,35 darunter): %d Felder, zu tief %d" % [crown_checked, crown_low])

	# 6. Einteilung gecacht je Registry-Revision
	var registry = load("res://scripts/terrain/terrain_registry.gd").new()
	var registered := 0
	for tile in tiles:
		registry.register_tile(tile)
		registered += 1
	LAYOUT.clear_cache()
	var l1 = LAYOUT.for_registry(registry)
	var l2 = LAYOUT.for_registry(registry)
	_check(l1 != null and l1 == l2, "Einteilung je Registry-Revision gecacht (%d Felder registriert, %.0f ms)" % [registered, float(l1.build_msec) if l1 != null else -1.0])
	_check(l1 != null and l1.massifs.size() == lay.massifs.size() and l1.cells.size() == lay.cells.size(), "Einteilung der Registry = Einteilung der Karte (%d Massive, %d Felder)" % [l1.massifs.size() if l1 != null else -1, l1.cells.size() if l1 != null else -1])
	registry.notify_tile_data_changed([])
	var l3 = LAYOUT.for_registry(registry)
	_check(l3 != null and l3 != l1, "neue Revision rechnet neu")
	registry.free()
	print("SCHAUKASTEN_HOEHE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

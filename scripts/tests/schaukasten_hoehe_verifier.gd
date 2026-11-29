extends SceneTree
## Paket A1 (Schaukasten): Hoehenpruefer fuer maps/schaukasten_gelaende.json. Kopflos, aendert nichts.
## Ergaenzt landscape_height_verifier NICHT (der prueft Satellit und Windbruch), sondern prueft nur den Schaukasten:
## 1. Karte laedt, explicit_hex_ramps_v1, Hoehenschritt 0,75, Kern 48 x 36 (Bildraum u 0..48, w 0..36).
## 2. Kanten der Landschaft = TILE.allows_step fuer alle Kanten im Kern.
## 3. Feste Regel (hoehe in der Feldmitte und auf Ringen 0,1 / 0,2 genau Standhoehe) fuer ALLE begehbaren Kernfelder, das sind
##    flacher Boden, Pfad, Strasse, Pad, bespielbare Hoehe und die Rampenfelder des Aufgangs. Massiv-Felder sind ausgenommen
##    (nicht begehbar, Stufe 4, Sichtsperre); es wird nur geprueft, dass sie nicht begehbar sind und Sicht sperren.
## 4. Aufgang begehbar: vom Landepad ueber die zwoelf Aufgangsfelder auf die Hoehe (Wegsuche mit TILE.allows_step); jedes begehbare
##    Feld der Hoehe ist erreichbar; kein Massivfeld ist erreichbar; die Hoehe ist ohne den Aufgang nicht erreichbar.
## 5. Massiv: Wandkanten an allen Kanten zum Boden gesperrt, Hoehe im Plateau nahe 4 Stufen (3,0).
## Ausgabe: SCHAUKASTEN_HOEHE passed=N failed=M
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const MAP := "res://maps/schaukasten_gelaende.json"
const TOL := 0.000001
const S2 := 1.4142135623730951
const PAD_UW := Vector2(21.5, 17.5)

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
	var meta: Dictionary = Dictionary(map.get_place_presentation().get("schaukasten", {}))
	var massiv_rect: Array = meta.get("massiv", [])
	var hoehe_rect: Array = meta.get("hoehe", [])
	if not _check(massiv_rect.size() == 4 and hoehe_rect.size() == 4, "Kartenangaben massiv/hoehe vorhanden"):
		quit(1)
		return
	var tiles: Array = Array(map.get_tiles())
	var by_cell := {}
	var core: Array = []
	var massiv: Array = []
	var hill: Array = []
	var ramps: Array = []
	for tile in tiles:
		var cell: Vector2i = tile.grid_position
		by_cell[cell] = tile
		var uw := _uw(cell)
		if not _in_core(uw):
			continue
		core.append(tile)
		if _in_rect(uw, massiv_rect):
			massiv.append(tile)
		elif _in_rect(uw, hoehe_rect):
			hill.append(tile)
		if TILE.is_explicit_ramp(tile):
			ramps.append(tile)
	print("INFO felder=%d kern=%d massiv=%d hoehe=%d rampenfelder=%d" % [tiles.size(), core.size(), massiv.size(), hill.size(), ramps.size()])
	_check(core.size() > 1900 and core.size() < 2100, "Kern hat etwa 48 x 36 Felder (%d)" % core.size())
	# A2 Runde 3: Massiv um einen Ring groesser (aeussere Ringe = Halde, Bjoern 29.11. 10:54 freigegeben): etwa 14 x 11.
	_check(massiv.size() >= 160 and massiv.size() <= 195, "Massiv etwa 14 x 11 Felder (%d)" % massiv.size())
	_check(hill.size() >= 55 and hill.size() <= 75, "Hoehe etwa 9 x 6 Felder (%d)" % hill.size())

	var field = FIELD.new()
	field.configure(tiles, step, 1.0, {}, String(map.get_map_name()))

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

	# 3. Feste Regel fuer alle begehbaren Kernfelder (Massiv ausgenommen)
	var massiv_walkable := 0
	var massiv_open := 0
	var massiv_level_bad := 0
	for tile in massiv:
		if bool(tile.walkable):
			massiv_walkable += 1
		if not bool(tile.blocks_los):
			massiv_open += 1
		if int(tile.height_level) != 4:
			massiv_level_bad += 1
	_check(massiv_walkable == 0 and massiv_open == 0 and massiv_level_bad == 0,
		"Massiv: nicht begehbar, Sichtsperre, Stufe 4 (begehbar %d, ohne Sperre %d, falsche Stufe %d)" % [massiv_walkable, massiv_open, massiv_level_bad])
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
	for tile in core:
		if bool(tile.walkable):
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
	_check(rule_points > 0 and rule_bad == 0, "feste Regel an %d Punkten von %d begehbaren Kernfeldern (verletzt %d, groesste Abweichung %.6f)" % [rule_points, rule_fields, rule_bad, worst])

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
	for tile in massiv:
		if seen.has(Vector2i(tile.grid_position)):
			massiv_reached += 1
	_check(massiv_reached == 0, "kein Massivfeld erreichbar (%d)" % massiv_reached)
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

	# 5. Massiv: Wandkanten und Plateauhoehe
	var wall_edges := 0
	var wall_open := 0
	var plateau_low := 0
	for tile in massiv:
		var cell: Vector2i = tile.grid_position
		for d in range(6):
			var n: Vector2i = cell + HEX.DIRECTIONS[d]
			var other = by_cell.get(n)
			if other == null or int(other.height_level) == int(tile.height_level):
				continue
			wall_edges += 1
			if not field.is_wall_edge(cell, d):
				wall_open += 1
		var center: Vector2 = HEX.axial_to_plane(Vector2(cell))
		var inner := true
		for d in HEX.DIRECTIONS:
			var o = by_cell.get(cell + d)
			if o == null or int(o.height_level) != 4:
				inner = false
				break
		# A2 Runde 3: die aeusseren Ringe sind Halde (gezeichnet niedriger), gemessen wird nur der Kern des Massivs.
		if inner and field.has_method("halde_ring") and int(field.halde_ring(cell)) > 0:
			inner = false
		# A2 Runde 7: die Oberkante ist absichtlich gebrochen und rund versetzt (bis ~0,5 Felder nach innen) - gemessen wird
		# nur, wer auch keinen Haldennachbarn hat (erster Kernring ist Kantenzone).
		if inner and field.has_method("halde_ring"):
			for d in HEX.DIRECTIONS:
				if int(field.halde_ring(cell + d)) > 0:
					inner = false
					break
		if inner and field.height_at(center.x, center.y) < 2.7:
			plateau_low += 1
	_check(wall_edges > 20 and wall_open == 0, "Massiv: alle %d Kanten zum Boden sind Wandkanten (offen %d)" % [wall_edges, wall_open])
	_check(plateau_low == 0, "Massiv: Plateau mindestens 2,7 hoch (zu niedrig: %d)" % plateau_low)
	print("SCHAUKASTEN_HOEHE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

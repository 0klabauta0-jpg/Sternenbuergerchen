extends SceneTree
## Paket L1 (Gelaende Stufe 4): Pruefer der Hoehenfunktion landscape_height_field.gd auf satellite_crash_site und
## windbruch_outpost. Kopflos, aendert nichts.
## 1. Kantenrechnung der Landschaft = TILE.allows_step (Rampenlogik explicit_hex_ramps_v1) fuer alle Kanten.
## 2. Feste Regel: fuer ALLE begehbaren Felder ist hoehe in Mitte und auf Ringen 0,1 / 0,2 Felder genau Standhoehe.
## 3. Gleiche Hoehe an Stueckgrenzen: Hoehenfunktion aus dem Raster beider Nachbarstuecke und die Randpunkte der Netze.
## 4. Netz: Punkte im Kernkreis begehbarer Felder liegen genau auf Standhoehe.
## 5. Zweimal rechnen ergibt dasselbe (neue Instanz, Punkte und Netze bitgleich).
## Ausgabe: LANDSCAPE_HEIGHT passed=N failed=M
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const MESH = preload("res://scripts/terrain/landscape_chunk_mesh.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const MAPS := ["res://maps/satellite_crash_site.json", "res://maps/windbruch_outpost.json"]
const TOL := 0.000001
const SEAM_TOL := 0.0001
const MESH_SAMPLE_CHUNKS := 48

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("LANDSCAPE_HEIGHT_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _run() -> void:
	for path in MAPS:
		var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(path)
		if not _check(map != null, "Karte laedt: %s" % path):
			continue
		_verify_map(map, path.get_file().get_basename())
	print("LANDSCAPE_HEIGHT passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _make_field(map) -> Object:
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), float(map.get_regional_height_step()), 1.0, {}, String(map.get_map_name()))
	return field


func _verify_map(map, name: String) -> void:
	var tiles: Array = Array(map.get_tiles())
	var step: float = float(map.get_regional_height_step())
	_check(step > 0.0, "%s: regionaler Hoehenschritt > 0 (%.3f)" % [name, step])
	var field = _make_field(map)
	if not _check(field != null and field.tile_count == tiles.size(), "%s: Hoehenfunktion gebacken" % name):
		return
	print("INFO %s bake_msec=%.1f tiles=%d height_edges=%d wall_edges=%d max_level=%.1f step=%.2f" % [name, field.bake_msec,
		tiles.size(), field.height_edge_count, field.wall_edge_count, field.max_level, step])
	var by_cell := {}
	for tile in tiles:
		by_cell[Vector2i(tile.grid_position)] = tile
	# 1. Kanten
	var edge_checked := 0
	var edge_bad := 0
	for tile in tiles:
		var cell: Vector2i = tile.grid_position
		for d in [0, 1, 5]:
			var other = by_cell.get(cell + HEX.DIRECTIONS[d])
			if other == null:
				continue
			edge_checked += 1
			var expected: bool = TILE.allows_step(tile, other)
			if field.edge_passable(cell, d) != expected:
				edge_bad += 1
				if edge_bad <= 5:
					print("INFO kante abweichend %s d=%d erwartet=%s" % [str(cell), d, str(expected)])
	_check(edge_checked > 0 and edge_bad == 0, "%s: begehbar/gesperrt wie TILE.allows_step fuer alle %d Kanten (abweichend %d)" % [name, edge_checked, edge_bad])
	# 2. Feste Regel fuer alle begehbaren Felder, nach Stuecken geordnet (Rasterzwischenspeicher).
	var by_chunk := {}
	for tile in tiles:
		if not bool(tile.walkable):
			continue
		var chunk: Vector2i = FIELD.chunk_of_cell(tile.grid_position)
		if not by_chunk.has(chunk):
			by_chunk[chunk] = []
		by_chunk[chunk].append(tile)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for radius in [0.1, 0.2]:
		for k in range(6):
			var angle := deg_to_rad(15.0 + 60.0 * float(k))
			offsets.append(Vector2(cos(angle), sin(angle)) * radius * 0.9999)
	var rule_points := 0
	var rule_bad := 0
	var worst := 0.0
	var started := Time.get_ticks_usec()
	var out := PackedFloat32Array()
	out.resize(7)
	var chunk_keys: Array = by_chunk.keys()
	chunk_keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for chunk: Vector2i in chunk_keys:
		var rg = field.region(chunk)
		for tile in by_chunk[chunk]:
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
						print("INFO regel verletzt %s p=%s h=%.6f soll=%.6f" % [str(tile.grid_position), str(p), out[0], exact])
	var rule_ms := float(Time.get_ticks_usec() - started) / 1000.0
	print("INFO %s regel_punkte=%d felder=%d stuecke=%d zeit_ms=%.0f regionen=%d region_ms=%.0f" % [name, rule_points, rule_points / offsets.size(),
		chunk_keys.size(), rule_ms, field.region_build_count, field.region_build_usec / 1000.0])
	_check(rule_points > 0 and rule_bad == 0, "%s: feste Regel an %d Punkten aller begehbaren Felder (verletzt %d, groesste Abweichung %.6f)" % [name, rule_points, rule_bad, worst])
	# Auswahl von Stuecken fuer Netz- und Grenzpruefung: Stuecke mit Wand zuerst, dann gleichmaessig verteilte.
	var wall_chunks: Array = []
	var other_chunks: Array = []
	var all_chunks: Array = []
	var seen := {}
	for tile in tiles:
		var chunk: Vector2i = FIELD.chunk_of_cell(tile.grid_position)
		if not seen.has(chunk):
			seen[chunk] = true
			all_chunks.append(chunk)
	all_chunks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var wall_count := 0
	for chunk: Vector2i in all_chunks:
		if field.region(chunk).has_wall:
			wall_count += 1
			if wall_chunks.size() < MESH_SAMPLE_CHUNKS / 2 and (wall_count % 7) == 1:
				wall_chunks.append(chunk)
		elif other_chunks.size() < MESH_SAMPLE_CHUNKS / 2 and (all_chunks.find(chunk) % 41) == 3:
			other_chunks.append(chunk)
	print("INFO %s stuecke=%d mit_wand=%d" % [name, all_chunks.size(), wall_count])
	var sample: Array = wall_chunks + other_chunks
	# 3a. Hoehenfunktion an Stueckgrenzen aus beiden Rastern.
	var seam_points := 0
	var seam_bad := 0
	var seam_worst := 0.0
	var out_b := PackedFloat32Array()
	out_b.resize(7)
	for chunk: Vector2i in sample:
		for neighbor_offset in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = chunk + neighbor_offset
			if not seen.has(other):
				continue
			var rg_a = field.region(chunk)
			var rg_b = field.region(other)
			for t in range(0, 8 * 8 + 1):
				var along := float(chunk.y * 8 if neighbor_offset.x == 1 else chunk.x * 8) - 0.5 + float(t) / 8.0
				var fixed := float((chunk.x + 1) * 8 if neighbor_offset.x == 1 else (chunk.y + 1) * 8) - 0.5
				var q := fixed if neighbor_offset.x == 1 else along
				var r := along if neighbor_offset.x == 1 else fixed
				var p: Vector2 = HEX.axial_to_plane(Vector2(q, r))
				field.eval_in(rg_a, p.x, p.y, out)
				field.eval_in(rg_b, p.x, p.y, out_b)
				seam_points += 1
				var diff := absf(out[0] - out_b[0])
				if diff > SEAM_TOL:
					seam_bad += 1
					seam_worst = maxf(seam_worst, diff)
	_check(seam_points > 0 and seam_bad == 0, "%s: Hoehenfunktion an %d Stueckgrenz-Punkten aus beiden Nachbarrastern gleich (abweichend %d, groesste %.6f)" % [name, seam_points, seam_bad, seam_worst])
	# 3b./4. Netze: Randpunkte gleich, Kernkreis exakt.
	var mesh_seam_points := 0
	var mesh_seam_bad := 0
	var mesh_seam_worst := 0.0
	var core_points := 0
	var core_bad := 0
	var build_usec := 0
	var built := 0
	var tris := 0
	var meshes := {}
	for chunk: Vector2i in sample:
		for c: Vector2i in [chunk, chunk + Vector2i(1, 0), chunk + Vector2i(0, 1)]:
			if not seen.has(c) or meshes.has(c):
				continue
			var data: Dictionary = MESH.build_arrays(field, c, MESH.detail_resolution(field, c), MESH.RES_STANDARD, true)
			meshes[c] = data
			build_usec += int(data["usec"])
			built += 1
			tris += int(data["triangles"])
	for c: Vector2i in meshes:
		var data: Dictionary = meshes[c]
		var verts: PackedVector3Array = data["vertices"]
		for v in verts:
			var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(v.x, v.z)))
			var tile = by_cell.get(cell)
			if tile == null or not bool(tile.walkable):
				continue
			var center: Vector2 = HEX.axial_to_plane(Vector2(cell))
			if Vector2(v.x, v.z).distance_to(center) <= 0.2:
				core_points += 1
				if absf(v.y - TILE.stand_height(tile) * step) > TOL:
					core_bad += 1
	for c: Vector2i in meshes:
		for neighbor_offset in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = c + neighbor_offset
			if not meshes.has(other):
				continue
			var a_data: Dictionary = meshes[c]
			var b_data: Dictionary = meshes[other]
			var ra: int = int(a_data["res"])
			var rb: int = int(b_data["res"])
			var base := mini(ra, rb)
			for t in range(0, 8 * base + 1):
				var ta := t * (ra / base)
				var tb := t * (rb / base)
				var va: Vector3
				var vb: Vector3
				var na := 8 * ra + 1
				var nb := 8 * rb + 1
				if neighbor_offset.x == 1:
					va = PackedVector3Array(a_data["vertices"])[ta * na + (na - 1)]
					vb = PackedVector3Array(b_data["vertices"])[tb * nb + 0]
				else:
					va = PackedVector3Array(a_data["vertices"])[(na - 1) * na + ta]
					vb = PackedVector3Array(b_data["vertices"])[0 * nb + tb]
				mesh_seam_points += 1
				var diff := va.distance_to(vb)
				if diff > SEAM_TOL:
					mesh_seam_bad += 1
					mesh_seam_worst = maxf(mesh_seam_worst, diff)
	print("INFO %s netze=%d dreiecke=%d bauzeit_ms_mittel=%.2f" % [name, built, tris, float(build_usec) / 1000.0 / maxf(1.0, float(built))])
	_check(core_points > 0 and core_bad == 0, "%s: Netzpunkte im Kernkreis (%d) genau auf Standhoehe (abweichend %d)" % [name, core_points, core_bad])
	_check(mesh_seam_points > 0 and mesh_seam_bad == 0, "%s: Netzrand an %d Punkten nahtlos (abweichend %d, groesste %.6f)" % [name, mesh_seam_points, mesh_seam_bad, mesh_seam_worst])
	# Uebersicht der ganzen Karte (2 Punkte je Feld, flache Stuecke 1): Dreiecke und Bauzeit.
	var overview: Dictionary = MESH.build_overview(field, all_chunks, null)
	print("INFO %s uebersicht_dreiecke=%d uebersicht_netze=%d uebersicht_ms=%.0f" % [name, int(overview["triangles"]), Array(overview["meshes"]).size(), float(overview["usec"]) / 1000.0])
	_check(int(overview["triangles"]) > 0 and int(overview["triangles"]) <= 1500000, "%s: Uebersicht ganze Karte hoechstens 1,5 Mio. Dreiecke (%d)" % [name, int(overview["triangles"])])
	# 5. Zweimal rechnen.
	var second = _make_field(map)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var lows := Vector2(INF, INF)
	var highs := Vector2(-INF, -INF)
	for tile in tiles:
		var p: Vector2 = HEX.axial_to_plane(Vector2(tile.grid_position))
		lows = lows.min(p)
		highs = highs.max(p)
	var same := 0
	var differ := 0
	for i in range(3000):
		var x := rng.randf_range(lows.x, highs.x)
		var z := rng.randf_range(lows.y, highs.y)
		var h1: float = field.height_at(x, z)
		var h2: float = second.height_at(x, z)
		if h1 == h2:
			same += 1
		else:
			differ += 1
	_check(differ == 0, "%s: zweimal gerechnet (neue Instanz) an 3000 Punkten bitgleich (abweichend %d)" % [name, differ])
	var mesh_same := true
	var compared := 0
	for c: Vector2i in meshes:
		if compared >= 8:
			break
		var again: Dictionary = MESH.build_arrays(second, c, int(meshes[c]["res"]), MESH.RES_STANDARD, true)
		compared += 1
		if PackedVector3Array(again["vertices"]) != PackedVector3Array(meshes[c]["vertices"]) or PackedInt32Array(again["indices"]) != PackedInt32Array(meshes[c]["indices"]):
			mesh_same = false
	_check(compared > 0 and mesh_same, "%s: %d Netze zweimal gebaut bitgleich" % [name, compared])

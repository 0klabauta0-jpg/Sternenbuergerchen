extends SceneTree
## Task DARSTELLUNG_RAND_2026_12_05: kurze Kriterienpruefer (kopflos, Struktur; Bildbelege getrennt).
## SB_DR_PART = gm02 | aschental | station | (leer = alle drei).
##
## gm02:      Kartenrand der Offset-Rechteck-Karte GM02. Rund um jedes Randfeld liegen Proben in der Ebene; jede Probe muss vom
##            Landschaftsnetz der Karte (Abdeckregel von landscape_chunk_mesh, Aufloesung 4 und 8) oder einem Dreieck des Rings
##            (landscape_ring, echte Blocknetze) gedeckt sein. Sonst scheint dort Himmel durch.
## aschental: (1) Naht Referenzgelaende/Hexfelder: Proben im Band +-0,6 Felder um den Rand des Referenzgelaendes muessen im
##            Referenzrechteck liegen oder auf ein gezeichnetes Hexfeld fallen. (2) Nebel: Der Fokuspunkt bleibt bei jeder
##            Zoomstufe vor dem Nebelbeginn (sonst wirken die Hexfelder in der Uebersicht durchscheinend).
## station:   station_outpost_192x192 streamt den Boden in 8x8-Stuecken. Jede Requisite (Kind der Ortsausstattung) ist genau
##            dann sichtbar, wenn ihr Ankerstueck geladen ist; auch nach einem Kameraschwenk.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const RING = preload("res://scripts/terrain/landscape_ring.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const ROW := 0.8660254037844386

var _passed := 0
var _failed := 0


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("DARSTELLUNG_RAND_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
		print("PASS: ", text)
	else:
		_failed += 1
		print("FAIL: ", text)
	return ok


func _run() -> void:
	var part := OS.get_environment("SB_DR_PART")
	if part.is_empty() or part == "gm02":
		_check_gm02_edge()
	if part.is_empty() or part == "aschental":
		await _check_aschental()
	if part.is_empty() or part == "station":
		await _check_station_props()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 and _passed > 0 else 1)


# ------------------------------------------------------------------ GM02 Rand

## Abdeckregel von landscape_chunk_mesh.build_arrays: Dreieck des Gitters (Aufloesung res) zaehlt, wenn eine Ecke in ein Kartenfeld rundet.
func _map_mesh_covers(field, axial: Vector2, res: int) -> bool:
	var u := (axial.x + 0.5) * float(res)
	var v := (axial.y + 0.5) * float(res)
	var i := floori(u)
	var j := floori(v)
	var corners: Array = [Vector2i(i + 1, j), Vector2i(i, j + 1)]
	corners.append(Vector2i(i, j) if (u - float(i)) + (v - float(j)) <= 1.0 else Vector2i(i + 1, j + 1))
	for c: Vector2i in corners:
		var point := Vector2(float(c.x) / float(res) - 0.5, float(c.y) / float(res) - 0.5)
		if field.tile_exists(HEX.round_axial(point)):
			return true
	return false


func _check_gm02_edge() -> void:
	var started := Time.get_ticks_msec()
	var map = MAP.load_from_file("res://maps/Ground_Mission02_128x128.json")
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), float(map.get_regional_height_step()), 1.0, {}, String(map.get_map_name()))
	var ring = RING.new()
	if not _check(ring.configure(field), "GM02: Ring konfiguriert (%d Bloecke)" % ring.block_keys.size()):
		return
	# Randfelder und die Bloecke, die sie beruehren.
	var edge_cells: Array = []
	var near_blocks := {}
	for tile in map.get_tiles():
		var cell: Vector2i = tile.grid_position
		for dir: Vector2i in HEX.DIRECTIONS:
			if not field.tile_exists(cell + dir):
				edge_cells.append(cell)
				for d2 in [Vector2i.ZERO, dir]:
					var c: Vector2i = cell + d2
					near_blocks[Vector2i(floori(float(c.x) / 32.0), floori(float(c.y) / 32.0))] = true
				break
	# Ringdreiecke der Randbloecke, nach Feld eingeteilt (Ebene, Zellen der Breite 1).
	var buckets := {}
	var triangle_count := 0
	for key: Vector2i in near_blocks:
		if not ring.block_chunks.has(key):
			continue
		var data: Dictionary = ring.block_arrays(key)
		var verts: PackedVector3Array = data["vertices"]
		var idx: PackedInt32Array = data["indices"]
		for t in range(0, idx.size(), 3):
			var tri := [Vector2(verts[idx[t]].x, verts[idx[t]].z), Vector2(verts[idx[t + 1]].x, verts[idx[t + 1]].z), Vector2(verts[idx[t + 2]].x, verts[idx[t + 2]].z),
				maxf(verts[idx[t]].y, maxf(verts[idx[t + 1]].y, verts[idx[t + 2]].y))]
			var lo: Vector2 = tri[0].min(tri[1]).min(tri[2])
			var hi: Vector2 = tri[0].max(tri[1]).max(tri[2])
			for bx in range(floori(lo.x), floori(hi.x) + 1):
				for bz in range(floori(lo.y), floori(hi.y) + 1):
					var bucket := Vector2i(bx, bz)
					if not buckets.has(bucket):
						buckets[bucket] = []
					buckets[bucket].append(tri)
			triangle_count += 1
	var samples := 0
	var holes := 0
	var first_hole := ""
	for cell: Vector2i in edge_cells:
		var centre: Vector2 = HEX.axial_to_plane(Vector2(cell))
		for radius in [0.2, 0.4, 0.5, 0.56, 0.62, 0.75]:
			for k in 24:
				var p: Vector2 = centre + Vector2.from_angle(float(k) * TAU / 24.0 + 0.01) * float(radius)
				var axial: Vector2 = HEX.plane_to_axial(p)
				samples += 1
				if _map_mesh_covers(field, axial, 4) and _map_mesh_covers(field, axial, 8):
					continue
				var covered := false
				for tri in buckets.get(Vector2i(floori(p.x), floori(p.y)), []):
					if Geometry2D.point_is_inside_triangle(p, tri[0], tri[1], tri[2]):
						covered = true
						break
				if not covered:
					holes += 1
					if first_hole.is_empty():
						first_hole = "Feld %s Ebene (%.2f, %.2f)" % [str(cell), p.x, p.y]
	print("INFO gm02 randfelder=%d proben=%d ringdreiecke=%d ms=%d" % [edge_cells.size(), samples, triangle_count, Time.get_ticks_msec() - started])
	_check(holes == 0, "GM02: Kartenrand ohne Luecke zwischen Kartennetz und Ring (%d von %d Proben offen, erste: %s)" % [holes, samples, first_hole])
	# Hoehensprung Kartenkante/Ring: Unter jedem Randfeld und den zwei ersten Ringfeldern davor liegt eine abgesenkte Flaeche
	# (unter der Stufe des Feldes), sonst sieht die Kamera unter der hoeheren Kante durch in den Himmel.
	var step: float = float(map.get_regional_height_step())
	var band := {}
	for cell: Vector2i in edge_cells:
		band[cell] = true
		for dir: Vector2i in HEX.DIRECTIONS:
			for dir2 in [Vector2i.ZERO] + Array(HEX.DIRECTIONS):
				var c: Vector2i = cell + dir + dir2
				if not field.tile_exists(c):
					band[c] = true
	var missing := 0
	var first_missing := ""
	for cell: Vector2i in band:
		var low: float = float(field.stand_ext_of(cell)) * step
		# Knapp neben der Mitte: die Mitte liegt genau auf der Diagonale des Vierecks (Kante zaehlt fuer kein Dreieck).
		var p: Vector2 = HEX.axial_to_plane(Vector2(cell)) + Vector2(0.07, 0.03)
		var found := false
		for tri in buckets.get(Vector2i(floori(p.x), floori(p.y)), []):
			if float(tri[3]) <= low - 0.05 and Geometry2D.point_is_inside_triangle(p, tri[0], tri[1], tri[2]):
				found = true
				break
		if not found:
			missing += 1
			if first_missing.is_empty():
				first_missing = str(cell)
	_check(missing == 0, "GM02: Unterfuellung unter Randband (%d Felder) ohne Luecke (%d fehlen, erstes %s)" % [band.size(), missing, first_missing])


# ------------------------------------------------------------------ Aschental

func _ground_drawn(view, tile) -> bool:
	if view.has_method("_reference_ground_drawn"):
		return bool(view.call("_reference_ground_drawn", tile))
	return not bool(view.call("_reference_owns_tile", tile))


func _check_aschental() -> void:
	var started := Time.get_ticks_msec()
	var map = MAP.load_from_file("res://maps/satellite_crash_site.json")
	var view = VIEW.new()
	root.add_child(view)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map, null, 30.0)
	for i in 4:
		await process_frame
	var reference = view.get("_reference_surface")
	if not _check(reference != null, "Aschental: Referenzgelaende geladen"):
		view.queue_free()
		return
	var cell: float = view.call("_get_3d_cell_size")
	var bounds: Rect2 = reference.plane_bounds
	var by_cell: Dictionary = view.get("_render_tile_by_grid")
	var samples := 0
	var open := 0
	var first_open := ""
	var edges := [
		[bounds.position, Vector2(bounds.end.x, bounds.position.y), Vector2(0, -1)],
		[Vector2(bounds.position.x, bounds.end.y), bounds.end, Vector2(0, 1)],
		[bounds.position, Vector2(bounds.position.x, bounds.end.y), Vector2(-1, 0)],
		[Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(1, 0)],
	]
	for edge in edges:
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		var outward: Vector2 = edge[2]
		var steps := ceili(a.distance_to(b) / (0.07 * cell))
		for s in steps + 1:
			var base: Vector2 = a.lerp(b, float(s) / float(steps))
			for offset in [-0.6, -0.3, -0.1, 0.03, 0.15, 0.3, 0.45, 0.6]:
				var p: Vector2 = base + outward * float(offset) * cell
				var grid: Vector2i = HEX.round_axial(HEX.plane_to_axial(p / cell))
				var tile = by_cell.get(grid)
				if tile == null:
					continue
				samples += 1
				if bounds.has_point(p) or _ground_drawn(view, tile):
					continue
				open += 1
				if first_open.is_empty():
					first_open = "Ebene (%.2f, %.2f) Feld %s" % [p.x, p.y, str(grid)]
	print("INFO aschental naht proben=%d ms=%d" % [samples, Time.get_ticks_msec() - started])
	_check(samples > 1000 and open == 0, "Aschental: Naht Referenzgelaende/Hexfelder geschlossen (%d von %d Proben ohne Boden, erste: %s)" % [open, samples, first_open])
	var environment = view.get("_reference_environment")
	if _check(environment != null and environment.fog_enabled, "Aschental: Referenznebel aktiv"):
		var camera: Camera3D = view.get("_camera")
		for size in [22.0, 60.0, 126.7, 300.0, 520.0]:
			view.set("_camera_size", size)
			view.call("_update_camera_transform")
			var focus: Vector3 = view.call("_grid_to_3d_position", Vector2(view.get("_focus_grid_position")), 0.0)
			var depth: float = camera.global_position.distance_to(focus)
			_check(environment.fog_depth_begin >= depth, "Aschental: Fokus vor dem Nebelbeginn bei Groesse %.0f (Abstand %.0f, Nebelbeginn %.0f)" % [size, depth, environment.fog_depth_begin])
	view.queue_free()
	for i in 3:
		await process_frame


# ------------------------------------------------------------------ Station 192

func _anchor_chunk(view, node: Node3D) -> Vector2i:
	var cell: float = view.call("_get_3d_cell_size")
	var grid: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(node.position.x, node.position.z) / cell))
	return Vector2i(floori(float(grid.x) / 8.0), floori(float(grid.y) / 8.0))


func _props_follow_chunks(view, label: String) -> void:
	var dressing: Node3D = view.get("_place_dressing_root")
	if not _check(is_instance_valid(dressing), "%s: Ortsausstattung vorhanden" % label):
		return
	var active: Dictionary = view.get("_visual_streaming_active_chunks")
	var shown := 0
	var hidden := 0
	var wrong: Array = []
	for child in dressing.get_children():
		if not child is Node3D:
			continue
		var expected: bool = active.has(_anchor_chunk(view, child))
		if expected:
			shown += 1
		else:
			hidden += 1
		if (child as Node3D).visible != expected:
			wrong.append(String(child.name))
	_check(shown > 0 and hidden > 0, "%s: Requisiten innerhalb und ausserhalb des Bodenfensters (%d / %d)" % [label, shown, hidden])
	_check(wrong.is_empty(), "%s: Requisiten folgen ihrem Bodenstueck (%d falsch: %s)" % [label, wrong.size(), ", ".join(PackedStringArray(wrong.slice(0, 6)))])
	# Strassenband: nur ueber geladenen Stuecken (Rechteck der geladenen Feldmitten plus 2 Felder Rand).
	var road = view.get("_built_road_deck")
	if is_instance_valid(road) and road is MeshInstance3D and (road as MeshInstance3D).mesh != null:
		var cell: float = view.call("_get_3d_cell_size")
		var loaded := Rect2()
		var first := true
		for chunk: Vector2i in active:
			for corner in [Vector2(chunk * 8), Vector2(chunk * 8 + Vector2i(7, 7)), Vector2(chunk.x * 8 + 7, chunk.y * 8), Vector2(chunk.x * 8, chunk.y * 8 + 7)]:
				var plane: Vector2 = HEX.axial_to_plane(corner) * cell
				loaded = Rect2(plane, Vector2.ZERO) if first else loaded.expand(plane)
				first = false
		var box: AABB = (road as MeshInstance3D).global_transform * (road as MeshInstance3D).mesh.get_aabb()
		var flat := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
		_check(loaded.grow(2.0 * cell).encloses(flat), "%s: Strassenband nur ueber geladenem Boden (Band %s, geladen %s)" % [label, str(flat), str(loaded)])


func _check_station_props() -> void:
	var map = MAP.load_from_file("res://maps/station_outpost_192x192.json")
	var view = VIEW.new()
	root.add_child(view)
	view.configure_from_map(map, null, 30.0)
	for i in 4:
		await process_frame
	if not _check(bool(view.get("_visual_streaming_active")) and Dictionary(view.get("_regional_tiles_by_chunk")).is_empty(), "Station 192: Hex-Sichtfenster ohne regionalen Pfad aktiv"):
		view.queue_free()
		return
	_props_follow_chunks(view, "Station 192 Start")
	# Schwenk zu einer Requisite, die bisher ausserhalb lag.
	var dressing: Node3D = view.get("_place_dressing_root")
	var active: Dictionary = view.get("_visual_streaming_active_chunks")
	var target: Node3D = null
	for child in dressing.get_children():
		if child is Node3D and not active.has(_anchor_chunk(view, child)):
			target = child
			break
	if target != null:
		var cell: float = view.call("_get_3d_cell_size")
		view.set("_focus_grid_position", HEX.plane_to_axial(Vector2(target.position.x, target.position.z) / cell))
		view.call("_refresh_visual_streaming_chunks")
		for i in 3:
			await process_frame
		_props_follow_chunks(view, "Station 192 nach Schwenk")
		_check(target.visible, "Station 192: angesteuerte Requisite %s nach Schwenk sichtbar" % target.name)
	view.queue_free()
	for i in 3:
		await process_frame

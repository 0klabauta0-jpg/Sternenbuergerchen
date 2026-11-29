extends SceneTree
## Paket N2.0: Kamera der Satelliten-Aufnahme bei Zoom 34 (gleiche Stelle wie gelaende_l3_capture_probe.gd) vermessen.
## Mit Fenster, Wegwerf-APPDATA:  godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/gelaende_n2_kamera_probe.gd
## Schreibt nach SB_N2_OUT (Vorgabe .../n2/daten): kamera_<zoom>.csv = je Hoehenkante in Reichweite die Bildpunkte
## (x1,y1,x2,y2 in 1280x720, an der Oberkante der hoeheren Seite) + begehbar-Flag, und kamera_<zoom>.txt mit den Boden-Eckpunkten.
## Nur lesen, aendert nichts.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const SIZE := Vector2i(1280, 720)
const MAP := "res://maps/satellite_crash_site.json"
const FOCUS_L0 := Vector2(207.1063, 1938.047)
const ZOOM := 34.0
const REACH := 60.0


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("N2_KAMERA_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _settle(view: Node, focus: Vector2) -> void:
	var stable := 0
	var last_key := ""
	for i in 900:
		view.set("_camera_size", ZOOM)
		view.call("focus_world_position", focus)
		await process_frame
		var pending: Array = view.get("_regional_pending_chunks")
		var key: String = str(view.get("_visual_streaming_active_chunk_key"))
		var lod_queue = view.get("_landscape_lod_queue")
		var lod_busy: bool = lod_queue is Array and not (lod_queue as Array).is_empty()
		if pending.is_empty() and key == last_key and not lod_busy:
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 12:
			break
	for i in 30:
		await process_frame


func _run() -> void:
	root.size = SIZE
	var out := OS.get_environment("SB_N2_OUT").strip_edges()
	if out == "":
		out = "C:/dev/SternenBuergerchen-builds/gelaende-2026-11-29/n2/daten"
	DirAccess.make_dir_recursive_absolute(out)
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	var step: float = float(map.get_regional_height_step())
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), step, 1.0, {}, String(map.get_map_name()))
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	for i in 10:
		await process_frame
	var plane: Vector2 = HEX.axial_to_plane(view.call("_world_to_grid_float", FOCUS_L0))
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(plane))
	await _settle(view, focus)
	var camera: Camera3D = view.get("_camera")
	var h: float = float(field.height_at(plane.x, plane.y))
	var d: Vector3 = -camera.global_transform.basis.z
	if absf(h) > 0.05 and d.y < -0.01:
		var f3: Vector3 = Vector3(plane.x, h, plane.y) + d * ((0.0 - h) / d.y)
		focus = view.call("_position_3d_to_world", f3)
		await _settle(view, focus)
	var vp: SubViewport = view.get("_subviewport")
	var vsize := Vector2(vp.size)
	var sc := Vector2(float(SIZE.x) / vsize.x, float(SIZE.y) / vsize.y)
	print("INFO viewport=", vsize, " fokus_plane=", plane, " hoehe=", h, " kamera=", camera.global_position, " blick=", d)
	# Boden-Eckpunkte des Bildes (y = 0 und y = 3, 6) und Mitte
	var meta := FileAccess.open("%s/kamera_%s.txt" % [out, str(ZOOM).replace(".", "_")], FileAccess.WRITE)
	meta.store_line("fokus_plane=%f,%f" % [plane.x, plane.y])
	for ground_y in [0.0, 3.0, 6.0]:
		for corner in [Vector2(0, 0), Vector2(vsize.x, 0), Vector2(vsize.x, vsize.y), Vector2(0, vsize.y), vsize * 0.5]:
			var o: Vector3 = camera.project_ray_origin(corner)
			var n: Vector3 = camera.project_ray_normal(corner)
			if absf(n.y) < 0.0001:
				continue
			var p: Vector3 = o + n * ((ground_y - o.y) / n.y)
			meta.store_line("boden y=%.1f bild=%d,%d plane=%f,%f" % [ground_y, int(corner.x * sc.x), int(corner.y * sc.y), p.x, p.z])
	meta.close()
	# Kanten
	var f := FileAccess.open("%s/kamera_%s.csv" % [out, str(ZOOM).replace(".", "_")], FileAccess.WRITE)
	f.store_line("x1,y1,x2,y2,begehbar,delta")
	var by_cell := {}
	for t in map.get_tiles():
		by_cell[Vector2i(t.grid_position)] = t
	var n_edges := 0
	for t in map.get_tiles():
		var c: Vector2i = t.grid_position
		var pa: Vector2 = HEX.axial_to_plane(Vector2(c))
		if pa.distance_to(plane) > REACH:
			continue
		for dd in [0, 1, 5]:
			var o = by_cell.get(c + HEX.DIRECTIONS[dd])
			if o == null:
				continue
			var sa: float = TILE.stand_height(t)
			var sb: float = TILE.stand_height(o)
			if is_equal_approx(sa, sb):
				continue
			var top := maxf(sa, sb) * step
			var pb: Vector2 = HEX.axial_to_plane(Vector2(c + HEX.DIRECTIONS[dd]))
			var mid := (pa + pb) * 0.5
			var dir := (pb - pa).normalized()
			var tang := Vector2(-dir.y, dir.x)
			var r := 0.5773502691896258 * 0.5
			var e1 := mid + tang * r
			var e2 := mid - tang * r
			var p1 := camera.unproject_position(Vector3(e1.x, top, e1.y))
			var p2 := camera.unproject_position(Vector3(e2.x, top, e2.y))
			f.store_line("%.1f,%.1f,%.1f,%.1f,%d,%.1f" % [p1.x * sc.x, p1.y * sc.y, p2.x * sc.x, p2.y * sc.y, 1 if TILE.allows_step(t, o) else 0, absf(sa - sb)])
			n_edges += 1
	f.close()
	print("INFO kanten=", n_edges)
	print("N2_KAMERA_DONE")
	quit(0)

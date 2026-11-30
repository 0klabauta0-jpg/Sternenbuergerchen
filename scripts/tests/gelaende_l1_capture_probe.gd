extends SceneTree
## Aufnahme- und Messprobe Paket L1 (Gelaende Stufe 4), erweitert gelaende_l0_measure_probe.gd: satellite_crash_site bei
## Kamerazoom 5,5 / 34 / 120 (dieselbe Stelle wie L0/K3) und eine Stelle mit Gebaeude, Landefeld und Platzhalter-Figuren.
## Nur Messung und Bilder, aendert nichts am Spiel.
## Schalter: Umgebungsvariable SB_GELAENDE_LANDSCHAFT = 1 (Landschaft) / 0 (Hexfelder). Bilder nach SB_MEASURE_OUT,
## Dateiname <stelle>_<zoom>_<SB_MEASURE_TAG>.png. Startet MIT Fenster (Wegwerf-APPDATA setzen!):
##   godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/gelaende_l1_capture_probe.gd
## Figuren (Paket N1.3): echte Tripo-Figuren ueber den Weg des Spiels (gelaende_figuren_helper.gd); Kapsel nur als Rueckfall.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const FIGUREN = preload("res://scripts/tests/gelaende_figuren_helper.gd")
const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES_MAX := 900
const MEASURE_FRAMES := 90
const MAP := "res://maps/satellite_crash_site.json"
const FOCUS_L0 := Vector2(207.1063, 1938.047)
const ZOOMS := [5.5, 34.0, 120.0]
## Gebaeudestelle: Halle "Satellitenregion Handel" (Ebene 32 / -10,4) und Landefeld (12,5 / 9,6); Blick dazwischen.
const BUILDING_PLANE := Vector2(26.0, -6.0)
const BUILDING_ZOOM := 9.0

var _tri_cache: Dictionary = {}


func _init() -> void:
	create_timer(1200.0).timeout.connect(func() -> void:
		print("MEASURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _mesh_counts(mesh: Mesh) -> Vector2i:
	if mesh == null:
		return Vector2i.ZERO
	var key: int = mesh.get_instance_id()
	if _tri_cache.has(key):
		return _tri_cache[key]
	var tris := 0
	if not (mesh is ArrayMesh):
		if mesh is PrimitiveMesh:
			var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays()
			if not arrays.is_empty():
				var indices = arrays[Mesh.ARRAY_INDEX]
				if indices != null and indices.size() > 0:
					tris = indices.size() / 3
				elif arrays[Mesh.ARRAY_VERTEX] != null:
					tris = arrays[Mesh.ARRAY_VERTEX].size() / 3
		_tri_cache[key] = Vector2i(tris, 0)
		return _tri_cache[key]
	var array_mesh := mesh as ArrayMesh
	for s in range(array_mesh.get_surface_count()):
		var n: int = array_mesh.surface_get_array_index_len(s)
		if n <= 0:
			n = array_mesh.surface_get_array_len(s)
		if array_mesh.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
			tris += n / 3
	_tri_cache[key] = Vector2i(tris, 0)
	return _tri_cache[key]


func _count(node: Node, acc: Dictionary) -> void:
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			acc["tris"] += _mesh_counts(mi.mesh).x
			if mi.name.begins_with("Landscape"):
				acc["landscape"] += _mesh_counts(mi.mesh).x
	elif node is MultiMeshInstance3D:
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			var n: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			acc["tris"] += _mesh_counts(mm.mesh).x * n
	for child in node.get_children():
		_count(child, acc)


func _settle(view: Node, zoom: float, focus: Vector2) -> Dictionary:
	var stable := 0
	var last_key := ""
	var settle := 0
	var t_settle := Time.get_ticks_usec()
	while settle < SETTLE_FRAMES_MAX:
		view.set("_camera_size", zoom)
		view.call("focus_world_position", focus)
		await process_frame
		settle += 1
		var pending: Array = view.get("_regional_pending_chunks")
		var key: String = str(view.get("_visual_streaming_active_chunk_key"))
		var lod_queue = view.get("_landscape_lod_queue")
		var lod_busy: bool = lod_queue is Array and not (lod_queue as Array).is_empty()
		# Paket L4: Ring in Scheiben und Kulissen-Modelle zuerst fertig bauen lassen
		if view.has_method("get_kulisse_debug_snapshot"):
			var ksnap: Dictionary = view.call("get_kulisse_debug_snapshot")
			lod_busy = lod_busy or (bool(ksnap.get("active", false)) and (int(ksnap.get("ring_pending", 0)) > 0 or not bool(ksnap.get("nodes_built", true))))
		if pending.is_empty() and key == last_key and not lod_busy and not _overview_pending(view):
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 10:
			break
	return {"frames": settle, "ms": float(Time.get_ticks_usec() - t_settle) / 1000.0}


func _measure(view: Node, shot: String, zoom: float, focus: Vector2, tag: String) -> void:
	var vp: SubViewport = view.get("_subviewport")
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var vp_rid: RID = vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	var settled: Dictionary = await _settle(view, zoom, focus)
	var wall: Array[float] = []
	var cpu := 0.0
	var gpu := 0.0
	var prim_sum := 0.0
	var calls_sum := 0.0
	var last_t := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		view.call("_request_viewport_redraw")
		await process_frame
		var now := Time.get_ticks_usec()
		if i > 5:
			wall.append(float(now - last_t) / 1000.0)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
			prim_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			calls_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		last_t = now
	var n := maxf(1.0, float(wall.size()))
	var acc := {"tris": 0, "landscape": 0}
	_count(view, acc)
	var mean := 0.0
	for v in wall:
		mean += v
	mean /= n
	wall.sort()
	var med: float = wall[wall.size() / 2] if not wall.is_empty() else 0.0
	var p95: float = wall[mini(wall.size() - 1, int(float(wall.size()) * 0.95))] if not wall.is_empty() else 0.0
	var chunks: Dictionary = view.get("_regional_chunk_nodes")
	var overview = view.get("_regional_overview_root")
	var ov_vis: bool = is_instance_valid(overview) and (overview as Node3D).visible
	print("MEASURE shot=%s zoom=%s tag=%s stuecke=%d uebersicht=%s settle_frames=%d settle_ms=%.0f tris_sichtbar=%d tris_landschaft=%d primitive_motor=%.0f drawcalls=%.0f bildzeit_ms=%.2f median=%.2f p95=%.2f cpu_ms=%.2f gpu_ms=%.2f" % [
		shot, str(zoom), tag, chunks.size(), str(ov_vis), int(settled.frames), float(settled.ms), int(acc.tris), int(acc.landscape),
		prim_sum / n, calls_sum / n, mean, med, p95, cpu / n, gpu / n])
	if view.has_method("get_landscape_debug_snapshot"):
		print("LANDSCAPE shot=%s zoom=%s %s" % [shot, str(zoom), JSON.stringify(view.call("get_landscape_debug_snapshot"))])
	if view.has_method("get_kulisse_debug_snapshot"):
		var ks: Dictionary = view.call("get_kulisse_debug_snapshot")
		print("KULISSE shot=%s zoom=%s %s" % [shot, str(zoom), JSON.stringify({"active": ks.get("active"), "landmarks": ks.get("landmarks"), "ring_rocks": ks.get("ring_rocks"), "placed": ks.get("placed"),
			"model_triangles": ks.get("model_triangles"), "nodes_msec": float(ks.get("nodes_usec", 0)) / 1000.0, "plan_msec": float(ks.get("plan_usec", 0)) / 1000.0, "ring": ks.get("ring")})])
	var out_dir := OS.get_environment("SB_MEASURE_OUT").strip_edges()
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var image: Image = vp.get_texture().get_image()
		if image != null and not image.is_empty():
			if image.get_size() != SIZE:
				image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
			image.save_png("%s/%s_%s_%s.png" % [out_dir, shot, str(zoom).replace(".", "_"), tag])
	RenderingServer.viewport_set_measure_render_time(vp_rid, false)


## Figuren um die Gebaeudestelle (Paket N1.3: echte Tripo-Figuren ueber den Weg des Spiels, Kapsel nur als Rueckfall).
func _add_placeholder_figures(view: Node, plane: Vector2) -> void:
	var root: Node3D = view.get("_world_root")
	var map = view.get("_terrain_map_data")
	if root == null or map == null:
		return
	var center: Vector2i = HEX.round_axial(HEX.plane_to_axial(plane))
	var placed := 0
	for offset in [Vector2i(-3, 1), Vector2i(-2, 2), Vector2i(-1, 3), Vector2i(1, 2), Vector2i(-4, 3), Vector2i(-5, 2), Vector2i(2, 3), Vector2i(-6, 4)]:
		var cell: Vector2i = center + offset
		var tile = map.call("get_tile_at_grid", cell)
		if tile == null or not bool(tile.walkable):
			continue
		FIGUREN.spawn(view, root, view.call("_grid_float_to_world", Vector2(cell)), placed, "PlatzhalterFigur_%d" % placed)
		placed += 1
	print("INFO figuren=%d um_feld=%s echt=%d rueckfall=%d" % [placed, str(center), FIGUREN.real_count, FIGUREN.fallback_count])


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = SIZE
	var tag := OS.get_environment("SB_MEASURE_TAG").strip_edges()
	if tag == "":
		tag = "probe"
	print("INFO headless=", DisplayServer.get_name() == "headless", " adapter=", RenderingServer.get_video_adapter_name(),
		" schalter_env=", OS.get_environment("SB_GELAENDE_LANDSCHAFT"))
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if map == null:
		print("MEASURE_FAIL map")
		quit(1)
		return
	var t0 := Time.get_ticks_usec()
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	var load_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	for i in 10:
		await process_frame
	print("MEASURE configure_from_map_ms=%.0f kartenfelder=%d tag=%s" % [load_ms, map.get_tiles().size(), tag])
	if view.has_method("get_landscape_debug_snapshot"):
		print("LANDSCAPE nach_laden %s" % JSON.stringify(view.call("get_landscape_debug_snapshot")))
	# Paket L2: SB_MEASURE_ZOOMS = "34" (Liste, Komma) nimmt nur diese Zoomstufen auf und endet danach (fuer "L2 einzeln").
	var zoom_list: Array = ZOOMS
	var zoom_text := OS.get_environment("SB_MEASURE_ZOOMS").strip_edges()
	if zoom_text != "":
		zoom_list = []
		for part in zoom_text.split(",", false):
			zoom_list.append(part.to_float())
	for zoom in zoom_list:
		await _measure(view, "satellite", float(zoom), FOCUS_L0, tag)
	if zoom_text != "":
		view.queue_free()
		for i in 5:
			await process_frame
		print("MEASURE_DONE")
		quit(0)
		return
	# Fuer die Bildtafel: wo liegt die Gebaeudestelle im Uebersichtsbild (Zoom 120)?
	var camera: Camera3D = view.get("_camera")
	var vp: SubViewport = view.get("_subviewport")
	if camera != null:
		var pixel: Vector2 = camera.unproject_position(Vector3(BUILDING_PLANE.x, 0.0, BUILDING_PLANE.y))
		print("PROJECT gebaeude_in_uebersicht x=%.1f y=%.1f viewport=%s" % [pixel.x, pixel.y, str(vp.size)])
	var building_focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(BUILDING_PLANE))
	_add_placeholder_figures(view, BUILDING_PLANE)
	await _measure(view, "gebaeude", BUILDING_ZOOM, building_focus, tag)
	# Zurueck auf 34 (Nachladen nach der Uebersicht) fuer eine zweite, ruhige Aufnahme derselben Stelle.
	await _measure(view, "satellite_wieder", 34.0, FOCUS_L0, tag)
	# Schattennachweis: dieselbe Stelle, Landschafts-Netz ohne Schattenwurf (nur in der Probe umgeschaltet).
	var switched := 0
	for node in view.find_children("LandscapeTerrain*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		switched += 1
	if switched > 0:
		print("INFO schattenwurf_aus_netze=%d" % switched)
		await _measure(view, "satellite_ohneschatten", 34.0, FOCUS_L0, tag)
	view.queue_free()
	for i in 5:
		await process_frame
	print("MEASURE_DONE")
	quit(0)


## Reviewfix P3 (30.11.): die Uebersicht wird ueber mehrere Bilder uebernommen; beim Einschwingen auf sie warten (Obergrenze =
## SETTLE_FRAMES_MAX), damit wie vor P3 die fertige Uebersicht gemessen/aufgenommen wird.
func _overview_pending(view: Node) -> bool:
	return view.has_method("_regional_overview_requested") and bool(view.call("_regional_overview_requested")) \
		and bool(view.get("_landscape_active")) and not bool(view.get("_landscape_overview_built"))

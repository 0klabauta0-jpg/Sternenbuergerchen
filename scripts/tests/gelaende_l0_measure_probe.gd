extends SceneTree
## Messprobe Paket L0 (Gelaende-Auftrag Stufe 4): Dreiecke, Bildzeit und geladene Stuecke auf satellite_crash_site und
## windbruch_outpost bei Kamerazoom 5,5 / 34 / 120. Nur Messung, aendert nichts am Spiel.
## Startet MIT Fenster (ohne --headless) fuer die Bildzeit; kopflos laufen nur die Zaehler (Bildzeit und Primitive = 0).
##
## Aufruf (Wegwerf-APPDATA setzen!): godot_console.exe --path . -s res://scripts/tests/gelaende_l0_measure_probe.gd
## Optional SB_MEASURE_OUT = Ordner, in den Bilder der Stellen (PNG) gelegt werden; ohne Variable keine Bilder.
## Stellen = dieselben wie die K3-Aufnahme-Probe (Kartenfelder windbruch (38,13)/(38,14), satellite (-4,45)/(-4,46)).
## Ausgabe je Karte und Zoom, Zeile "MEASURE ...", am Ende MEASURE_DONE.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES_MAX := 600
const MEASURE_FRAMES := 90
const SHOTS := [
	{"name": "windbruch", "map": "res://maps/windbruch_outpost.json", "focus": Vector2(3644.726, 1883.237)},
	{"name": "satellite", "map": "res://maps/satellite_crash_site.json", "focus": Vector2(207.1063, 1938.047)},
]
const ZOOMS := [5.5, 34.0, 120.0]

var _tri_cache: Dictionary = {}


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("MEASURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _mesh_counts(mesh: Mesh) -> Vector2i:
	## x = Dreiecke, y = Linien
	if mesh == null:
		return Vector2i.ZERO
	var key: int = mesh.get_instance_id()
	if _tri_cache.has(key):
		return _tri_cache[key]
	var tris := 0
	var lines := 0
	if not (mesh is ArrayMesh):
		# Grundformen (Zylinder, Quader ...): Dreiecke ueber get_faces (klein).
		# (get_faces liest vom Renderserver und liefert kopflos 0, darum get_mesh_arrays der Grundform.)
		var plain := Vector2i.ZERO
		if mesh is PrimitiveMesh:
			var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays()
			if not arrays.is_empty():
				var indices = arrays[Mesh.ARRAY_INDEX]
				if indices != null and indices.size() > 0:
					plain.x = indices.size() / 3
				elif arrays[Mesh.ARRAY_VERTEX] != null:
					plain.x = arrays[Mesh.ARRAY_VERTEX].size() / 3
		_tri_cache[key] = plain
		return plain
	var array_mesh := mesh as ArrayMesh
	for s in range(array_mesh.get_surface_count()):
		var n: int = array_mesh.surface_get_array_index_len(s)
		if n <= 0:
			n = array_mesh.surface_get_array_len(s)
		var prim: int = array_mesh.surface_get_primitive_type(s)
		if prim == Mesh.PRIMITIVE_TRIANGLES:
			tris += n / 3
		elif prim == Mesh.PRIMITIVE_TRIANGLE_STRIP:
			tris += maxi(n - 2, 0)
		elif prim == Mesh.PRIMITIVE_LINES:
			lines += n / 2
		elif prim == Mesh.PRIMITIVE_LINE_STRIP:
			lines += maxi(n - 1, 0)
	var result := Vector2i(tris, lines)
	_tri_cache[key] = result
	return result


## Zaehlt sichtbare Netze unterhalb von node. Rueckgabe {tris, lines, mesh_nodes, multimesh_nodes, instances}.
func _count(node: Node, acc: Dictionary) -> void:
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var c := _mesh_counts(mi.mesh)
			acc["tris"] += c.x
			acc["lines"] += c.y
			acc["mesh_nodes"] += 1
	elif node is MultiMeshInstance3D:
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			var n: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			var c := _mesh_counts(mm.mesh)
			acc["tris"] += c.x * n
			acc["lines"] += c.y * n
			acc["multimesh_nodes"] += 1
			acc["instances"] += n
	for child in node.get_children():
		_count(child, acc)


func _new_acc() -> Dictionary:
	return {"tris": 0, "lines": 0, "mesh_nodes": 0, "multimesh_nodes": 0, "instances": 0}


func _measure(view: Node, map_name: String, zoom: float, focus: Vector2) -> void:
	var vp: SubViewport = view.get("_subviewport")
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var vp_rid: RID = vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	view.set("_camera_size", zoom)
	view.call("focus_world_position", focus)
	# Einschwingen: bis die Nachlade-Warteschlange leer ist und der Schluessel der aktiven Stuecke 10 Bilder gleich bleibt.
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
		if pending.is_empty() and key == last_key and not _overview_pending(view):
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 10:
			break
	var settle_ms: float = float(Time.get_ticks_usec() - t_settle) / 1000.0
	# Messung: Bildzeit (Wanduhr zwischen zwei Bildern), CPU/GPU-Renderzeit des Fensters, Primitive laut Motor.
	var wall: Array[float] = []
	var cpu: Array[float] = []
	var gpu: Array[float] = []
	var prim_sum := 0.0
	var calls_sum := 0.0
	var last_t := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		view.call("_request_viewport_redraw")
		await process_frame
		var now := Time.get_ticks_usec()
		if i > 5:
			wall.append(float(now - last_t) / 1000.0)
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			prim_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			calls_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		last_t = now
	var n := maxf(1.0, float(wall.size()))
	var acc := _new_acc()
	_count(view, acc)
	var chunks: Dictionary = view.get("_regional_chunk_nodes")
	var chunk_vis := 0
	var chunk_acc := _new_acc()
	for chunk in chunks:
		var node: Node3D = chunks[chunk]
		if is_instance_valid(node) and node.visible:
			chunk_vis += 1
			_count(node, chunk_acc)
	var overview = view.get("_regional_overview_root")
	var ov_vis: bool = is_instance_valid(overview) and (overview as Node3D).visible
	var ov_acc := _new_acc()
	if ov_vis:
		_count(overview, ov_acc)
	var active: Dictionary = view.get("_visual_streaming_active_chunks")
	var retained: Dictionary = view.get("_regional_retained_chunks")
	wall.sort()
	var med: float = wall[wall.size() / 2] if not wall.is_empty() else 0.0
	var p95: float = wall[mini(wall.size() - 1, int(float(wall.size()) * 0.95))] if not wall.is_empty() else 0.0
	print("MEASURE map=%s zoom=%s stuecke_geladen=%d stuecke_aktiv=%d stuecke_sichtbar=%d stuecke_zurueckgehalten=%d uebersicht=%s settle_frames=%d settle_ms=%.0f" % [
		map_name, str(zoom), chunks.size(), active.size(), chunk_vis, retained.size(), str(ov_vis), settle, settle_ms])
	print("MEASURE map=%s zoom=%s tris_sichtbar_gesamt=%d tris_stuecke=%d tris_uebersicht=%d tris_uebriges=%d linien_gesamt=%d netz_knoten=%d multimesh_knoten=%d instanzen=%d" % [
		map_name, str(zoom), acc["tris"], chunk_acc["tris"], ov_acc["tris"], int(acc["tris"]) - int(chunk_acc["tris"]) - int(ov_acc["tris"]),
		acc["lines"], acc["mesh_nodes"], acc["multimesh_nodes"], acc["instances"]])
	print("MEASURE map=%s zoom=%s bildzeit_ms_mittel=%.2f median=%.2f p95=%.2f cpu_render_ms=%.2f gpu_render_ms=%.2f primitive_motor=%.0f drawcalls_motor=%.0f fps_monitor=%.0f" % [
		map_name, str(zoom), _mean(wall), med, p95, _mean(cpu), _mean(gpu), prim_sum / n, calls_sum / n, Performance.get_monitor(Performance.TIME_FPS)])
	var out_dir := OS.get_environment("SB_MEASURE_OUT").strip_edges()
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var image: Image = vp.get_texture().get_image()
		if image != null and not image.is_empty():
			if image.get_size() != SIZE:
				image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
			image.save_png("%s/%s_%s.png" % [out_dir, map_name, str(zoom).replace(".", "_")])
	RenderingServer.viewport_set_measure_render_time(vp_rid, false)


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var s := 0.0
	for v in values:
		s += v
	return s / float(values.size())


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = SIZE
	print("INFO headless=", DisplayServer.get_name() == "headless", " adapter=", RenderingServer.get_video_adapter_name())
	for shot in SHOTS:
		var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(String(shot.map))
		if map == null:
			print("MEASURE_FAIL map ", shot.map)
			continue
		var t0 := Time.get_ticks_usec()
		var view = VIEW.new()
		root.add_child(view)
		if view.has_method("set_mission_atmosphere_enabled"):
			view.set_mission_atmosphere_enabled(true)
		view.configure_from_map(map)
		var load_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		for i in 10:
			await process_frame
		print("MEASURE map=%s configure_from_map_ms=%.0f kartenfelder=%d" % [shot.name, load_ms, map.get_tiles().size()])
		for zoom in ZOOMS:
			await _measure(view, String(shot.name), float(zoom), shot.focus)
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

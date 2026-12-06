extends SceneTree
## Weltraum P4: native Aufnahmen und Leistungsmessung der Stationsszenen (Polisa gegen Wrack).
## Ohne --headless starten, z. B.:
## SB_WRACK_SIZE=1920x1080 godot --path . --rendering-method forward_plus --resolution 1920x1080 -s res://scripts/tests/wrackstation_p4_capture.gd
## SB_WRACK_STATION=wrack|polisa (Standard wrack), SB_WRACK_VISUAL_OUT=<Ordner>,
## SB_WRACK_NO_ASTEROIDS=1 blendet die Asteroiden-Kulisse aus, SB_WRACK_PERF=1 misst statt zu fotografieren.
## Kamera und Licht wie die Polisa-Aufnahme (polisa_tote_raeume_capture.gd), orthografisch.
const SPIELBLICK_DIR := Vector3(.4393, .9039, .9866)
const SHOTS := {
	"wrack": [
		["spielblick", Vector3(-22, 0, 14), 66.0, SPIELBLICK_DIR],
		["station", Vector3(-18, 1, 4), 145.0, Vector3(0.65, 1, 0.9)],
		["draufsicht", Vector3(-18, 0, -2), 120.0, Vector3(0, 1, 0.02)],
		["steg_wrack", Vector3(-4, 0, 24), 40.0, SPIELBLICK_DIR],
		["frachtraum", Vector3(-26, 0, 10), 30.0, SPIELBLICK_DIR],
		["verwaltung", Vector3(-37, 0, -30), 32.0, SPIELBLICK_DIR],
	],
	"polisa": [
		["spielblick", Vector3(-22, 0, 14), 66.0, SPIELBLICK_DIR],
		["station", Vector3(-18, 1, 4), 145.0, Vector3(0.65, 1, 0.9)],
		["draufsicht", Vector3(-18, 0, -2), 120.0, Vector3(0, 1, 0.02)],
		["frachtraum", Vector3(-26, 0, 10), 30.0, SPIELBLICK_DIR],
		["verwaltung", Vector3(-37, 0, -30), 32.0, SPIELBLICK_DIR],
	],
}
const MAPS := {"wrack": "res://maps/wrackstation.json", "polisa": "res://maps/polisa_station.json"}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var which := OS.get_environment("SB_WRACK_STATION")
	if which.is_empty(): which = "wrack"
	var perf := OS.get_environment("SB_WRACK_PERF") == "1"
	# Das Projekt setzt 1920x1080 als Viewport; SB_WRACK_SIZE=1280x720 gilt hier ausdrücklich
	# (Engine-Argumente wie --resolution kommen bei OS.get_cmdline_args nicht an).
	var wanted := Vector2i(1920, 1080)
	var requested := OS.get_environment("SB_WRACK_SIZE")
	if requested.contains("x"):
		wanted = Vector2i(int(requested.get_slice("x", 0)), int(requested.get_slice("x", 1)))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(wanted)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = wanted
	var root_node := Node3D.new()
	root.add_child(root_node)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-56.0, -35.0, 0.0)
	light.light_energy = 1.15
	root_node.add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("0b0f17")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("aabad4")
	environment.environment.ambient_light_energy = 0.82
	root_node.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 1000.0
	root_node.add_child(camera)
	camera.make_current()
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAPS[which]))
	var prop: String = map.place_presentation.props[0].path
	var began := Time.get_ticks_usec()
	var packed := load(prop) as PackedScene
	var station: Node3D = packed.instantiate()
	root_node.add_child(station)
	var load_ms := (Time.get_ticks_usec() - began) / 1000.0
	await process_frame
	var size := root.get_visible_rect().size
	var out := OS.get_environment("SB_WRACK_VISUAL_OUT")
	if out.is_empty(): out = "user://wrackstation_p4"
	DirAccess.make_dir_recursive_absolute(out)
	var tag := "%s_%dx%d" % [which, int(size.x), int(size.y)]
	if perf:
		await _measure(camera, which, tag, load_ms, station, out)
		return
	for shot: Array in SHOTS[which]:
		_aim(camera, shot)
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var saved := root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [tag, shot[0]]))
		if saved != OK:
			quit(1)
			return
	print("WRACK P4 CAPTURE ", which, " ", prop, " out=", out, " size=", size)
	root_node.queue_free()
	await process_frame
	quit(0)


func _aim(camera: Camera3D, shot: Array) -> void:
	var focus: Vector3 = shot[1]
	camera.position = focus + Vector3(shot[3]).normalized() * 145.0
	camera.look_at(focus, Vector3.UP if Vector3(shot[3]).normalized().y < 0.99 else Vector3(0, 0, -1))
	camera.size = shot[2]


## Bildzeit im Spielblick und in der Übersicht: CPU- und GPU-Renderzeit je Bild, nach Aufwärmen.
func _measure(camera: Camera3D, which: String, tag: String, load_ms: float, station: Node3D, out: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var report := {"station": which, "load_instantiate_ms": load_ms, "asteroids": OS.get_environment("SB_WRACK_NO_ASTEROIDS") != "1",
		"metrics": station.get_meta("wrack_visual_metrics", station.get_meta("polisa_visual_metrics", {})),
		"renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(), "views": {}}
	for shot: Array in [SHOTS[which][0], SHOTS[which][1]]:
		_aim(camera, shot)
		for i in 60: await process_frame
		var frame: Array[float] = []
		var gpu: Array[float] = []
		var cpu: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in 240:
			await process_frame
			var now := Time.get_ticks_usec()
			frame.append((now - last) / 1000.0)
			last = now
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
		report.views[shot[0]] = {"frame_ms": frame, "render_cpu_ms": cpu, "render_gpu_ms": gpu,
			"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
	var file := FileAccess.open(out.path_join("perf_%s_%s.json" % [tag, "mit" if report.asteroids else "ohne"]), FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("WRACK P4 PERF ", tag, " load_ms=", load_ms)
	quit(0)

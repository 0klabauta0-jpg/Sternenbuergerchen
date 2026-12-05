extends SceneTree
## Polisar: native Vorher/Nachher-Aufnahmen der aktiven Stationsszene aus der
## Klinik-Abnahmekamera (Spielblick: Fokus (0, 0, 13.7), Groesse 66).
## Ohne --headless starten, z. B.:
## godot --path . --rendering-method forward_plus --resolution 1920x1080 -s res://scripts/tests/polisa_tote_raeume_capture.gd
## Ausgabeordner: SB_POLISA_VISUAL_OUT. SB_POLISA_NO_FILLER=1 blendet die Fuellteile aus (Vorher-Bild).
const SPIELBLICK_DIR := Vector3(.4393, .9039, .9866)
const SHOTS := [
	["spielblick", Vector3(0, 0, 13.70835), 66.0, SPIELBLICK_DIR],
	["station", Vector3(0, 1, 3), 145.0, Vector3(0.65, 1, 0.9)],
	["draufsicht", Vector3(0, 0, -5), 120.0, Vector3(0, 1, 0.02)],
	["heck_links", Vector3(-30, 0, -24), 44.0, SPIELBLICK_DIR],
	["heck_rechts", Vector3(30, 0, -24), 44.0, SPIELBLICK_DIR],
	["mitte_laeden", Vector3(0, 0, -6), 40.0, SPIELBLICK_DIR],
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var root_node := Node3D.new()
	root.add_child(root_node)
	var active_map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/polisa_station.json"))
	var map_prop: String = active_map.place_presentation.props[0].path
	var station: Node3D = load(map_prop).instantiate()
	root_node.add_child(station)
	await process_frame
	var filler := station.find_child("PolisarDeadSpaceFiller", true, false) as Node3D
	if filler != null and OS.get_environment("SB_POLISA_NO_FILLER") == "1":
		filler.visible = false
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-56.0, -35.0, 0.0)
	light.light_energy = 1.15
	root_node.add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("151d28")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("aabad4")
	environment.environment.ambient_light_energy = 0.82
	root_node.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 1000.0
	root_node.add_child(camera)
	camera.make_current()
	var out := OS.get_environment("SB_POLISA_VISUAL_OUT")
	if out.is_empty(): out = "user://polisa_tote_raeume"
	DirAccess.make_dir_recursive_absolute(out)
	for shot: Array in SHOTS:
		var focus: Vector3 = shot[1]
		camera.position = focus + Vector3(shot[3]).normalized() * 145.0
		camera.look_at(focus, Vector3.UP if Vector3(shot[3]).normalized().y < 0.99 else Vector3(0, 0, -1))
		camera.size = shot[2]
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var saved := root.get_texture().get_image().save_png(out.path_join(String(shot[0]) + ".png"))
		if saved != OK:
			quit(1)
			return
	print("POLISA TOTE RAEUME CAPTURE ", map_prop, " filler=", filler != null and filler.visible, " out=", out)
	root_node.queue_free()
	await process_frame
	quit(0)

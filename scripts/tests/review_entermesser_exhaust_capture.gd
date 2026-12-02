extends SceneTree
## Fixed native view of the actual Cutlass helper and terrain flight emitters.
## The image records a presentation fixture, not a played campaign.
const MODEL = preload("res://Assets/curated/frontier_illustrated_20261101/ships_pass05_astra_ultra/refinement_03/cutlass_01.glb")
const FLIGHT = preload("res://scripts/terrain/mission_flight_visual.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1100, 760)
	var world := Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color(0.10, 0.13, 0.17)
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color(0.76, 0.83, 0.92)
	sky.ambient_light_energy = 0.65
	environment.environment = sky
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.4
	world.add_child(sun)
	var craft := Node3D.new()
	craft.scale = Vector3.ONE * 0.22
	world.add_child(craft)
	craft.add_child(MODEL.instantiate())
	var visual: Node3D = FLIGHT.new()
	craft.add_child(visual)
	visual.configure_cutlass_ref03()
	visual.set_flight_phase("inbound")
	var view: Node = VIEW.new()
	for anchor in [Vector3(-4.86, 2.8, -8.0), Vector3(4.86, 2.8, -8.0)]:
		var emitter: CPUParticles3D = view.call("_air_make_emitter", "fixture", 0)
		world.add_child(emitter)
		emitter.global_position = craft.to_global(anchor)
		emitter.emitting = true
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.0
	camera.position = Vector3(8, 6, -12)
	world.add_child(camera)
	camera.look_at(Vector3(0, 0.7, -0.5))
	camera.current = true
	for tick in 150:
		visual.advance_visual(1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var output := OS.get_environment("SB_EXHAUST_CAPTURE")
	if output.is_empty() or root.get_texture().get_image().save_png(output) != OK:
		printerr("EXHAUST_CAPTURE_FAILED")
		quit(1)
		return
	print("EXHAUST_CAPTURE ", output)
	view.free()
	world.queue_free()
	await process_frame
	quit(0)

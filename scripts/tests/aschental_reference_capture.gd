extends SceneTree
## Native terrain comparison through the actual map view. The optional JSON
## baseline must be the previously saved Aschental version. The script draws
## neither HUD nor units; the gameplay verifier covers those independently.
##
## godot --rendering-method forward_plus --path . --script
##   res://scripts/tests/aschental_reference_capture.gd -- --out=<directory>
##   --before=<previous map JSON>

const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REFERENCE = preload("res://scripts/terrain/aschental_reference_surface.gd")
const SIZE := Vector2i(1920, 1080)
const CURRENT_MAP := "res://maps/satellite_crash_site.json"
const SAMPLE_COUNT := 60


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func(): quit(97))
	call_deferred("_capture")


func _capture() -> void:
	var output := ""
	var before := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		if arg.begins_with("--before="):
			before = arg.trim_prefix("--before=")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("A graphical Godot run and --out=<directory> are required.")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Failed to create image output " + output)
		quit(2)
		return
	root.size = SIZE
	root.content_scale_size = SIZE
	var current = MAP.load_from_file(CURRENT_MAP)
	if current == null:
		quit(2)
		return
	var reference := REFERENCE.new()
	if not reference.configure(current.get_place_presentation().get("aschental_reference", {})):
		push_error("The current Aschental map is missing its recovered terrain.")
		quit(2)
		return
	if not before.is_empty():
		var old = MAP.load_from_file(before)
		if old == null or not await _shot(old, reference, output.path_join("Aschental-Vorher.png"), true):
			quit(2)
			return
	var success := await _shot(current, reference, output.path_join("Aschental-Referenzblick.png"), false)
	quit(0 if success else 2)


func _shot(map, reference: REFERENCE, target: String, baseline: bool) -> bool:
	var view := VIEW.new()
	root.add_child(view)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	view.set_authoring_markers_visible(false)
	view.set_hex_grid_visible(true)

	if baseline:
		var old_focus := reference.world_position(REFERENCE.REFERENCE_FOCUS) - Vector3.UP * reference.elevation
		view.set("_camera_size", REFERENCE.REFERENCE_CAMERA_SIZE * reference.metres_to_world)
		view.focus_world_position(view.call("_position_3d_to_world", old_focus))
	elif not view.frame_aschental_reference():
		view.free()
		return false

	for i in range(75):
		view.call("_request_viewport_redraw", true)
		await process_frame
	var camera: Camera3D = view.get("_camera")
	if baseline:
		var y_shift := Vector3.UP * reference.elevation
		camera.global_position = reference.world_position(REFERENCE.REFERENCE_CAMERA) - y_shift
		camera.look_at(reference.world_position(REFERENCE.REFERENCE_FOCUS) - y_shift, Vector3.UP)
		camera.near = 0.05 * reference.metres_to_world
		camera.far = 600.0 * reference.metres_to_world
	var viewport := camera.get_viewport() as SubViewport
	print("ASCHENTAL MAPPED SURFACE ", view.get_landscape_debug_snapshot())
	print("ASCHENTAL CAMERA ", camera.global_position, " size ", camera.size, " basis ", camera.global_basis)
	if not baseline:
		var center_tile = view.call("_pick_tile_at_screen_position", Vector2(viewport.size) * 0.5)
		if center_tile == null:
			view.free()
			push_error("The recovered camera center must pick a registered gameplay hex.")
			return false
		print("ASCHENTAL REGISTERED HEX ", center_tile.grid_position)

	var frame_ms: Array[float] = []
	for i in range(SAMPLE_COUNT):
		var start := Time.get_ticks_usec()
		view.call("_request_viewport_redraw", true)
		await RenderingServer.frame_post_draw
		frame_ms.append(float(Time.get_ticks_usec() - start) * 0.001)
	frame_ms.sort()
	print("ASCHENTAL RENDER ", target, " ", viewport.size, " 60 frame redraws: median ",
		frame_ms[SAMPLE_COUNT / 2], "ms, p95 ", frame_ms[ceili(SAMPLE_COUNT * 0.95) - 1], "ms; calls ",
		viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), " triangles ",
		viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
	var image := viewport.get_texture().get_image()
	var result := image != null and image.get_size() == SIZE and image.save_png(target) == OK
	view.free()
	await process_frame
	return result

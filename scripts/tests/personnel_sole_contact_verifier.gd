extends SceneTree
## Verify real skinned soles in grounded standing, walking and stationary crouch clips.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const UNIT = preload("res://scripts/npc/test_unit.gd")
const SKIN = preload("res://scripts/tests/homepod_massprobe/massprobe_figur.gd")
const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const CROUCH_CLIPS := ["crouchIdle", "crouchShoot"]


func _initialize() -> void:
	call_deferred("_probe")


func _probe() -> void:
	var capture := OS.get_cmdline_user_args().has("--capture")
	if capture and not ISOLATION.require_isolated_user_data(): return
	var view := VIEW.new()
	var viewport := _create_capture_stage() if capture else null
	var figures: Array[Node3D] = []
	var failed := 0
	for armor: String in ["suit", "light", "medium", "heavy"]:
		var actor := UNIT.new()
		actor.unit_id = armor
		actor.team_id = "team_alpha"
		actor.armor_id = armor
		actor.weapon_1_id = "rifle"
		var proxy := view.call("_create_unit_proxy", actor) as Node3D
		var stage: Node = viewport if capture else root
		stage.add_child(proxy)
		if capture: proxy.position.x = (float(figures.size()) - 1.5) * 1.25
		proxy.position.y = VIEW.UNIT_SURFACE_LIFT
		var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
		for clip: String in ["idle", "walk", "walkShoot", "crouchIdle", "crouchShoot"]:
			if player == null or not player.has_animation(clip):
				failed += 1
				print("SOLE ", armor, " ", clip, " missing animation")
				continue
			player.play(clip, 0.0)
			player.advance(0.0)
			var min_gap := INF
			var max_gap := -INF
			for i in 19:
				player.seek(player.current_animation_length * float(i) / 19.0, true)
				var sole_height := (SKIN.posed_bounds(proxy).position.y + proxy.position.y) / SCALE.UNITS_PER_METER
				min_gap = minf(min_gap, sole_height)
				max_gap = maxf(max_gap, sole_height)
			var largest_gap := maxf(absf(min_gap), absf(max_gap))
			if largest_gap > 0.02:
				failed += 1
			print("SOLE ", armor, " ", clip, " signed_range_m=", Vector2(min_gap, max_gap), " max_abs_m=", largest_gap)
		if capture: figures.append(proxy)
		else: proxy.free()
		actor.free()
	if capture:
		for clip: String in CROUCH_CLIPS:
			if not await _capture(view, viewport, figures, clip): failed += 1
		viewport.free()
	view.free()
	await process_frame
	print("PERSONNEL_SOLE_CONTACT failed=", failed)
	quit(0 if failed == 0 else 1)


func _create_capture_stage() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("263644")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.75
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	light.shadow_enabled = true
	viewport.add_child(light)
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(6.0, 0.12, 1.9)
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("567482")
	floor_mesh.material = floor_material
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.position.y = -0.06
	viewport.add_child(floor)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.0
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.4, 8.0), Vector3(0.0, 0.62, 0.0))
	return viewport


func _capture(view: Node, viewport: SubViewport, figures: Array[Node3D], clip: String) -> bool:
	if DisplayServer.get_name() == "headless": return false
	for proxy: Node3D in figures:
		var aimed := clip == "crouchShoot"
		var weapon := "aimed" if aimed else "lowered"
		for frame in 8:
			view.call("_update_unit_visual_animation", proxy, false, aimed, 0.05, weapon, "crouch")
		var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
		if player == null or player.current_animation != clip: return false
		player.seek(player.current_animation_length * 0.42, true)
		view.call("_update_unit_weapon_aim_pose", proxy, {}, weapon)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty(): return false
	var path := "user://personnel_contact_%s.png" % clip
	var saved := image.save_png(path)
	print("SOLE_NATIVE ", ProjectSettings.globalize_path(path), " saved=", saved == OK)
	return saved == OK

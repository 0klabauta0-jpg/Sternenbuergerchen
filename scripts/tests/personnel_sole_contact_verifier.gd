extends SceneTree
## Verify the skinned body's ground contact through the tactical animation set.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const UNIT = preload("res://scripts/npc/test_unit.gd")
const SKIN = preload("res://scripts/tests/homepod_massprobe/massprobe_figur.gd")
const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const GEOMETRY = preload("res://scripts/tests/personnel_sole_geometry.gd")
const BALANCE = preload("res://scripts/tests/personnel_crouch_balance.gd")
const MODELS = preload("res://scripts/terrain/personnel_model_catalog.gd")
const CROUCH_CLIPS := ["crouchIdle", "crouchShoot"]
const GROUNDED_CLIPS := ["idle", "standShoot", "walk", "walkShoot", "run", "runShoot", "crouchIdle",
	"crouchShoot", "crouchWalk", "crouchWalkShoot", "crouchRunShoot", "death"]
const LEG_BONES := ["UpperLeg", "LowerLeg", "Foot"]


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
		var skeleton := proxy.find_child("GeneralSkeleton", true, false) as Skeleton3D
		var skinned := proxy.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.skin != null)
		if skeleton == null or skinned.size() != 1:
			failed += 1
			print("SOLE ", armor, " missing imported skinned body")
			proxy.free()
			actor.free()
			continue
		var body := skinned.front() as MeshInstance3D
		for clip: String in GROUNDED_CLIPS:
			if player == null or not player.has_animation(clip):
				failed += 1
				print("SOLE ", armor, " ", clip, " missing animation")
				continue
			player.play(clip, 0.0)
			player.advance(0.0)
			var min_gap := INF
			var max_gap := -INF
			# Front tilt, largest contact error, rear heel lift and lowest knee.
			var quality := Vector4(0.0, 0.0, INF, INF)
			var min_margins := Vector2(INF, INF)
			var crouch := clip in CROUCH_CLIPS
			var samples := 61 if clip == "death" else 59
			var intervals := samples - 1 if clip == "death" else samples
			for i in samples:
				player.seek(player.current_animation_length * float(i) / float(intervals), true)
				var sole_height := (SKIN.posed_bounds(proxy).position.y + proxy.position.y) / SCALE.UNITS_PER_METER
				min_gap = minf(min_gap, sole_height)
				max_gap = maxf(max_gap, sole_height)
				if crouch:
					var pose := _crouch_measurements(skeleton, body)
					var current: Vector4 = pose.quality
					quality = Vector4(maxf(quality.x, current.x), maxf(quality.y, current.y), minf(quality.z, current.z), minf(quality.w, current.w))
					min_margins = min_margins.min(pose.margins)
			var largest_gap := maxf(absf(min_gap), absf(max_gap))
			var jogging := clip == "run" or clip == "runShoot"
			var max_lift := 0.09 if jogging else (0.035 if clip == "death" else 0.02)
			if min_gap < -0.02 or max_gap > max_lift or (jogging and max_gap < 0.02):
				failed += 1
			print("SOLE ", armor, " ", clip, " signed_range_m=", Vector2(min_gap, max_gap), " max_abs_m=", largest_gap)
			if clip == "death":
				player.advance(0.1)
				var final_height := (SKIN.posed_bounds(proxy).position.y + proxy.position.y) / SCALE.UNITS_PER_METER
				var held := not player.is_playing() and absf(final_height) <= 0.02
				print("DEATH ", armor, " held=", held, " final_height_m=", final_height)
				if not held:
					failed += 1
			if crouch:
				var animation := player.get_animation(clip)
				var loop_delta := _loop_rotation_error(animation)
				player.seek(animation.length - 0.001, true)
				player.advance(0.002)
				var wrapped := player.current_animation == clip and player.current_animation_position < 0.003
				print("CROUCH ", armor, " ", clip, " sole_tilt_deg=", quality.x, " contact_abs_m=", quality.y,
					" rear_heel_gap_m=", quality.z, " min_knee_m=", quality.w, " loop_deg=", loop_delta, " wrapped=", wrapped)
				print("BALANCE ", armor, " ", clip, " margin_m=", min_margins.x, " kit_margin_m=", min_margins.y)
				if quality.x > 5.0 or quality.y > 0.02 or quality.z < 0.025 or quality.w < 0.12 or loop_delta > 1.0 or not wrapped:
					failed += 1
				if min_margins.x < 0.004 or min_margins.y < 0.0:
					failed += 1
		if not _moving_crouch_matches_source(player, armor): failed += 1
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


func _crouch_measurements(skeleton: Skeleton3D, body: MeshInstance3D) -> Dictionary:
	var left := _sole(skeleton, body, "Left")
	var right := _sole(skeleton, body, "Right")
	if int(left.faces) < 10 or int(right.faces) < 10:
		return {"quality": Vector4(INF, INF, -INF, -INF), "margins": Vector2(-INF, -INF)}
	var front := _sole_support(skeleton, "Left", left.points)
	var rear := _sole_support(skeleton, "Right", right.points)
	var min_knee := minf(_bone_world(skeleton, "LeftLowerLeg").y, _bone_world(skeleton, "RightLowerLeg").y)
	var support_error := maxf(absf(front.x), maxf(absf(rear.x), absf(rear.y)))
	return {"quality": Vector4(left.tilt_deg, support_error, rear.z - rear.y, min_knee / SCALE.UNITS_PER_METER),
		"margins": BALANCE.support_margins(skeleton, left.points, right.points)}


func _sole(skeleton: Skeleton3D, body: MeshInstance3D, side: String) -> Dictionary:
	var bones: Array[int] = [skeleton.find_bone(side + "Foot"), skeleton.find_bone(side + "Toes"), skeleton.find_bone(side + "LowerLeg")]
	return GEOMETRY.measure(skeleton, body, bones)


## The rear foot should rest on its toe while the heel stays raised. Divide
## the measured underside of each posed boot along its own ground heading.
func _sole_support(skeleton: Skeleton3D, side: String, points: PackedVector3Array) -> Vector3:
	var direction := (_bone_world(skeleton, side + "Toes") - _bone_world(skeleton, side + "Foot")).slide(Vector3.UP).normalized()
	var span := Vector2(INF, -INF)
	for point in points:
		span.x = minf(span.x, point.dot(direction))
		span.y = maxf(span.y, point.dot(direction))
	var heights := Vector3(INF, INF, INF)
	for point in points:
		heights.x = minf(heights.x, point.y)
		var along := point.dot(direction)
		if along >= lerpf(span.x, span.y, 0.55): heights.y = minf(heights.y, point.y)
		if along <= lerpf(span.x, span.y, 0.33): heights.z = minf(heights.z, point.y)
	return heights / SCALE.UNITS_PER_METER


func _bone_world(skeleton: Skeleton3D, name: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin


func _loop_rotation_error(clip: Animation) -> float:
	var rotation_error := 0.0
	for side: String in ["Left", "Right"]:
		for bone: String in LEG_BONES:
			var target := NodePath("%GeneralSkeleton:" + side + bone)
			var track := clip.find_track(target, Animation.TYPE_ROTATION_3D)
			if track < 0: return INF
			var first := clip.rotation_track_interpolate(track, 0.0)
			var last := clip.rotation_track_interpolate(track, clip.length - 0.001)
			rotation_error = maxf(rotation_error, rad_to_deg(first.angle_to(last)))
	return rotation_error


func _moving_crouch_matches_source(player: AnimationPlayer, armor: String) -> bool:
	var source := MODELS.load_library_clip("ual1/Crouch_Fwd")
	var moving := player.get_animation("crouchWalk") if player != null and player.has_animation("crouchWalk") else null
	if moving == null or source == null or not is_equal_approx(moving.length, source.length): return false
	for side: String in ["Left", "Right"]:
		for bone: String in LEG_BONES:
			var target := NodePath("%GeneralSkeleton:" + side + bone)
			var source_track := source.find_track(target, Animation.TYPE_ROTATION_3D)
			var moving_track := moving.find_track(target, Animation.TYPE_ROTATION_3D)
			if source_track < 0 or moving_track < 0: return false
			for i in 19:
				var time := moving.length * float(i) / 19.0
				var expected := source.rotation_track_interpolate(source_track, time)
				if not expected.is_equal_approx(moving.rotation_track_interpolate(moving_track, time)): return false
	print("MOVING_CROUCH ", armor, " six leg tracks match Crouch_Fwd")
	return true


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

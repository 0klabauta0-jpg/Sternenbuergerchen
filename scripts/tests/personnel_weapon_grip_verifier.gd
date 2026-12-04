extends SceneTree

const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const UNIT := preload("res://scripts/npc/test_unit.gd")
const GEOMETRY := preload("res://scripts/tests/personnel_weapon_grip_geometry.gd")
const SKIN := preload("res://scripts/tests/homepod_massprobe/massprobe_figur.gd")
const SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const CASES := [
	["idle", false, "lowered", "idle"],
	["standShoot", false, "aimed", "idle"],
	["idle", false, "ready", "idle"],
	["walk", true, "lowered", "tactical"],
	["walkShoot", true, "aimed", "tactical"],
	["runShoot", true, "aimed", "travel"],
	["run", true, "lowered", "travel"],
	["crouchRunShoot", true, "aimed", "crouch_run"],
	["crouchWalk", true, "lowered", "crouch_walk"],
	["crouchWalkShoot", true, "aimed", "crouch_walk"],
	["crouchShoot", false, "aimed", "crouch"],
	["crouchIdle", false, "lowered", "crouch"],
]
var _checks := 0
var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var view := VIEW.new()
	for armor: String in ["suit", "light", "medium", "heavy"]:
		for kind: String in ["pistol", "rifle"]:
			var actor := UNIT.new()
			actor.unit_id = armor + "_" + kind
			actor.team_id = "team_bravo" if kind == "pistol" else "team_alpha"
			actor.weapon_1_id = kind
			actor.weapon_2_id = "none"
			actor.armor_id = armor
			root.add_child(actor)
			var preview := PREVIEW.new()
			root.add_child(preview)
			preview.update_actor(actor, {"armor": armor, "weapon_1": kind})
			var preview_model: Node3D = preview.get("_model")
			_check_contact(view, preview_model, kind, actor.unit_id + " preview")
			_check_preview_carry(view, preview_model, actor.unit_id)
			preview.update_actor(actor, {"armor": armor, "weapon_1": ""})
			var empty: Node3D = preview.get("_model")
			var open_hand := view.call("_find_first_skeleton", empty) as Skeleton3D
			var player_idle := view.call("_find_unit_visual_animation_player", empty) as AnimationPlayer
			var idle := player_idle.get_animation("idle")
			var finger_track := idle.find_track(NodePath("%GeneralSkeleton:RightMiddleIntermediate"), Animation.TYPE_ROTATION_3D)
			var finger := open_hand.find_bone("RightMiddleIntermediate")
			var expected := idle.rotation_track_interpolate(finger_track, player_idle.current_animation_position)
			_check(not empty.has_meta("unit_weapon_grip_profile") and view.call("_find_unit_blaster_visual_node", empty) == null
				and absf(open_hand.get_bone_pose_rotation(finger).dot(expected)) > 0.99999, actor.unit_id + " unarmed preview keeps the original idle finger track")
			preview.free()
			var proxy := view.call("_create_unit_proxy", actor) as Node3D
			root.add_child(proxy)
			proxy.position.y = VIEW.UNIT_SURFACE_LIFT
			var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
			for index in CASES.size():
				var pose: Array = CASES[index]
				_check_transition(view, proxy, player, pose, index > 0, actor.unit_id)
				_check(player.current_animation == pose[0], actor.unit_id + " runtime selects " + str(pose[0]))
				_check_contact(view, proxy, kind, actor.unit_id + " " + str(pose[0]) + " " + str(pose[2]))
			_check_visual_pivots(view, proxy, actor.unit_id)
			proxy.free()
			actor.free()
	view.free()
	await process_frame
	print("PERSONNEL_WEAPON_GRIP checks=", _checks, " failed=", _failures)
	quit(0 if _failures == 0 else 1)


func _check_preview_carry(view: Node, proxy: Node3D, tag: String) -> void:
	var weapon := view.call("_find_unit_blaster_visual_node", proxy) as Node3D
	if weapon == null:
		_check(false, tag + " preview misses hand weapon")
		return
	var socket := weapon.get_parent() as BoneAttachment3D
	var mesh := view.call("_find_unit_weapon_primary_mesh", weapon) as MeshInstance3D
	var skeleton := view.call("_find_first_skeleton", proxy) as Skeleton3D
	var hand := skeleton.find_bone("RightHand")
	_check(socket != null and socket.transform.is_equal_approx(skeleton.get_bone_global_pose(hand)), tag + " preview socket follows the sampled wrist")
	var muzzle := -mesh.global_basis.z.normalized()
	_check(muzzle.y < -0.65, "%s preview carries the weapon lowered (vertical dot %.3f)" % [tag, muzzle.y])


func _check_transition(view: Node, proxy: Node3D, player: AnimationPlayer, pose: Array, compare: bool, tag: String) -> void:
	var skeleton := view.call("_find_first_skeleton", proxy) as Skeleton3D
	var hand := skeleton.find_bone("RightHand")
	var previous_hand := skeleton.get_bone_global_pose(hand).basis.get_rotation_quaternion()
	var outgoing := player.current_animation
	var max_turn := 0.0
	var lowest := INF
	for frame in 20:
		view.call("_update_unit_visual_animation", proxy, pose[1], pose[2] == "aimed", 1.0 / 60.0, pose[2], pose[3])
		if frame == 0:
			view.call("_update_unit_weapon_aim_pose", proxy, {}, pose[2])
		skeleton.force_update_all_bone_transforms()
		var current_hand := skeleton.get_bone_global_pose(hand).basis.get_rotation_quaternion()
		max_turn = maxf(max_turn, rad_to_deg(previous_hand.angle_to(current_hand)))
		previous_hand = current_hand
		lowest = minf(lowest, (SKIN.posed_bounds(proxy).position.y + proxy.position.y) / SCALE.UNITS_PER_METER)
	if compare:
		_check(max_turn < 30.0 and lowest > -0.02, "%s %s -> %s hand_step_deg=%.2f floor_m=%.4f" % [tag, outgoing, pose[0], max_turn, lowest])


func _check_contact(view: Node, proxy: Node3D, kind: String, tag: String) -> void:
	var weapon := view.call("_find_unit_blaster_visual_node", proxy) as Node3D
	var expected := "waffe_kompakt_01" if kind == "pistol" else "waffe_gewehr_01"
	if not _check(weapon != null and String(weapon.name).ends_with(expected), tag + " exact equipped mesh"):
		return
	var skeleton := view.call("_find_first_skeleton", proxy) as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var skin: MeshInstance3D = proxy.find_children("*", "MeshInstance3D", true, false).filter(
		func(part: MeshInstance3D) -> bool: return part.skin != null).front()
	var mesh := view.call("_find_unit_weapon_primary_mesh", weapon) as MeshInstance3D
	var distances := GEOMETRY.distances_mm(skeleton, skin, weapon, mesh)
	var close := distances.values().filter(func(gap: float) -> bool: return gap < 10.0)
	_check(close.size() >= 2, tag + " two or more skinned fingers at the grip " + str(distances))


func _check_visual_pivots(view: Node, proxy: Node3D, tag: String) -> void:
	var weapon := view.call("_find_unit_blaster_visual_node", proxy) as Node3D
	if not _check(weapon.has_meta("unit_calibrated_grip_point"), tag + " carries the measured grip pivot"):
		return
	var grip: Vector3 = weapon.get_meta("unit_calibrated_grip_point")
	var baseline := weapon.transform * grip
	view.call("_update_unit_weapon_aim_pose", proxy, {}, "ready")
	_check(baseline.distance_to(weapon.transform * grip) < 0.0001, tag + " ready pitch stays on the grip")
	var mesh := view.call("_find_unit_weapon_primary_mesh", weapon) as MeshInstance3D
	var mesh_point := mesh.to_local(weapon.to_global(grip))
	view.call("_update_unit_weapon_child_aim_yaw", weapon, 20.0, true)
	_check(mesh_point.distance_to(mesh.to_local(weapon.to_global(grip))) < 0.001, tag + " aim yaw stays on the grip")
	view.call("_update_unit_weapon_child_aim_yaw", weapon, 0.0, false)


func _check(ok: bool, label: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", label)
	return ok

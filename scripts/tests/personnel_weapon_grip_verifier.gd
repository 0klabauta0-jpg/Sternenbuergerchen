extends SceneTree

const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const UNIT := preload("res://scripts/npc/test_unit.gd")
const GEOMETRY := preload("res://scripts/tests/personnel_weapon_grip_geometry.gd")
const CASES := [
	["idle", false, "lowered", "idle"],
	["walk", true, "lowered", "tactical"],
	["run", true, "lowered", "travel"],
	["walkShoot", true, "aimed", "tactical"],
	["idle", false, "ready", "idle"],
	["standShoot", false, "aimed", "idle"],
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
			_check_contact(view, preview.get("_model"), kind, actor.unit_id + " preview")
			preview.update_actor(actor, {"armor": armor, "weapon_1": ""})
			var empty: Node3D = preview.get("_model")
			var open_hand := view.call("_find_first_skeleton", empty) as Skeleton3D
			var finger := open_hand.find_bone("RightMiddleIntermediate")
			_check(not empty.has_meta("unit_weapon_grip_profile") and open_hand.get_bone_pose_rotation(finger).is_equal_approx(
				open_hand.get_bone_rest(finger).basis.get_rotation_quaternion()), actor.unit_id + " unarmed preview stays in its resting finger pose")
			preview.free()
			var proxy := view.call("_create_unit_proxy", actor) as Node3D
			root.add_child(proxy)
			var player := view.call("_find_unit_visual_animation_player", proxy) as AnimationPlayer
			for pose: Array in CASES:
				for frame in 20:
					view.call("_update_unit_visual_animation", proxy, pose[1], pose[2] == "aimed", 0.016, pose[2], pose[3])
					view.call("_update_unit_weapon_aim_pose", proxy, {}, pose[2])
				_check(player.current_animation == pose[0], actor.unit_id + " runtime selects " + str(pose[0]))
				_check_contact(view, proxy, kind, actor.unit_id + " " + str(pose[0]) + " " + str(pose[2]))
			_check_visual_pivots(view, proxy, actor.unit_id)
			proxy.free()
			actor.free()
	view.free()
	await process_frame
	print("PERSONNEL_WEAPON_GRIP checks=", _checks, " failed=", _failures)
	quit(0 if _failures == 0 else 1)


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

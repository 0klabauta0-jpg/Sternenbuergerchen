extends SceneTree

const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const SOLE := preload("res://scripts/tests/personnel_sole_geometry.gd")
const TEST_UNIT := preload("res://scripts/npc/test_unit.gd")
const MODEL_CATALOG := preload("res://scripts/terrain/personnel_model_catalog.gd")
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const ISOLATION := preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAX_SOLE_TILT_DEG := 5.0

var _failures := 0
var _checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if not ISOLATION.require_isolated_user_data(): return
	for armor: String in ["suit", "light", "medium", "heavy"]:
		for weapon: String in ["none", "pistol", "rifle"]:
			_check_preview(armor, weapon, "idle")
			_check_preview(armor, weapon, "a_pose")
	await process_frame
	print("PERSONNEL_PREVIEW_FEET checks=%d failed=%d" % [_checks, _failures])
	quit(1 if _failures else 0)

func _check_preview(armor: String, weapon: String, mode: String) -> void:
	var actor := TEST_UNIT.new()
	actor.unit_id = "preview_feet_%s_%s" % [armor, weapon]
	actor.team_id = "team_alpha"
	actor.armor_id = armor
	actor.weapon_1_id = weapon
	var preview := PREVIEW.new()
	if mode == "a_pose": preview.pose_mode = mode
	root.add_child(preview)
	preview.update_actor(actor, {"armor": armor, "weapon_1": weapon}, {})
	var model: Node3D = preview.get("_model")
	var label := armor + "/" + weapon + "/" + mode
	_check(String(preview.get_meta("preview_pose", "")) == mode, label + " shows the requested presentation pose")
	if _check(is_instance_valid(model) and model.get_meta("unit_model_family", "") == MODEL_CATALOG.FAMILY and model.get_meta("unit_model_armor_id", "") == armor, label + " uses the actual imported armor"):
		var skeletons := model.find_children("*", "Skeleton3D", true, false)
		var meshes := model.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.skin != null)
		if _check(skeletons.size() == 1 and meshes.size() == 1, label + " contains one imported skeleton and skinned body mesh"):
			var skeleton := skeletons.front() as Skeleton3D
			var left := skeleton.find_bone("LeftUpperLeg")
			var right := skeleton.find_bone("RightUpperLeg")
			if _check(left >= 0 and right >= 0, label + " contains the two hip joints"):
				var across := skeleton.get_bone_global_pose(left).origin - skeleton.get_bone_global_pose(right).origin
				var forward := across.cross(Vector3.UP).normalized()
				var facing := (skeleton.global_basis * forward).normalized()
				_check(facing.dot(Vector3.BACK) > 0.999, label + " faces the preview camera")
				for side: String in ["Left", "Right"]:
					_check_foot(skeleton, meshes.front(), side, forward, label, mode == "idle")
			if mode == "idle":
				var player := model.find_child("UnitVisualAnimationPlayer", true, false) as AnimationPlayer
				_check(player != null and not player.is_playing() and player.assigned_animation == "idle", label + " holds a sampled idle frame")
				var original := preview.get("_model") as Node3D
				preview.update_actor(actor, {"armor": armor, "weapon_1": weapon}, {})
				_check(preview.get("_model") == original, label + " retains the existing preview on an unchanged refresh")
				preview.pose_mode = "rest"
				preview.update_actor(actor, {"armor": armor, "weapon_1": weapon}, {})
				_check(not is_instance_valid(original) and preview.get_meta("preview_pose") == "rest", label + " can switch to diagnostic rest on the same actor")
	preview.free()
	actor.free()

func _check_foot(skeleton: Skeleton3D, body: MeshInstance3D, side: String, forward: Vector3, label: String, idle: bool) -> void:
	var foot := skeleton.find_bone(side + "Foot")
	var toes := skeleton.find_bone(side + "Toes")
	var shin := skeleton.find_bone(side + "LowerLeg")
	if not _check(foot >= 0 and toes >= 0 and shin >= 0, label + " has " + side + " boot joints"):
		return
	var posed_toe := skeleton.get_bone_global_pose(toes).origin - skeleton.get_bone_global_pose(foot).origin
	var heading := Vector3(posed_toe.x, 0.0, posed_toe.z).normalized()
	var measured := SOLE.measure(skeleton, body, [foot, toes, shin])
	var detail := "%s/%s sole_tilt=%.2f° faces=%d forward_dot=%.3f" % [label, side, measured.tilt_deg, measured.faces, heading.dot(forward)]
	_check(heading.dot(forward) >= 0.999 and measured.faces >= 10 and measured.tilt_deg <= MAX_SOLE_TILT_DEG, detail)
	if idle and measured.faces >= 10:
		var height := INF
		for point: Vector3 in measured.points:
			height = minf(height, point.y / FIELD_SCALE.UNITS_PER_METER)
		_check(absf(height) <= 0.02, "%s/%s sole clearance %.4f m" % [label, side, height])

func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok: _failures += 1
	print("PASS " if ok else "FAIL ", message)
	return ok

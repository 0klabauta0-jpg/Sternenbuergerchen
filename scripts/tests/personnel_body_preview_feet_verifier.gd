extends SceneTree

const PREVIEW := preload("res://scripts/ui/components/personnel_body_preview.gd")
const TEST_UNIT := preload("res://scripts/npc/test_unit.gd")
const MODEL_CATALOG := preload("res://scripts/terrain/personnel_model_catalog.gd")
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
			_check_preview(armor, weapon)
	await process_frame
	print("PERSONNEL_PREVIEW_FEET checks=%d failed=%d" % [_checks, _failures])
	quit(1 if _failures else 0)

func _check_preview(armor: String, weapon: String) -> void:
	var actor := TEST_UNIT.new()
	actor.unit_id = "preview_feet_%s_%s" % [armor, weapon]
	actor.team_id = "team_alpha"
	actor.armor_id = armor
	actor.weapon_1_id = weapon
	var preview := PREVIEW.new()
	root.add_child(preview)
	preview.update_actor(actor, {"armor": armor, "weapon_1": weapon}, {})
	var model: Node3D = preview.get("_model")
	var label := armor + "/" + weapon
	if _check(is_instance_valid(model) and model.get_meta("unit_model_family", "") == MODEL_CATALOG.FAMILY and model.get_meta("unit_model_armor_id", "") == armor, label + " uses the actual imported armor"):
		var skeletons := model.find_children("*", "Skeleton3D", true, false)
		var meshes := model.find_children("*", "MeshInstance3D", true, false).filter(func(part: MeshInstance3D) -> bool: return part.skin != null)
		if _check(skeletons.size() == 1 and meshes.size() == 1, label + " contains one imported skeleton and skinned body mesh"):
			var skeleton := skeletons.front() as Skeleton3D
			var left := skeleton.find_bone("LeftUpperLeg")
			var right := skeleton.find_bone("RightUpperLeg")
			if _check(left >= 0 and right >= 0, label + " contains the two hip joints"):
				var across := skeleton.get_bone_global_rest(left).origin - skeleton.get_bone_global_rest(right).origin
				var forward := across.cross(Vector3.UP).normalized()
				for side: String in ["Left", "Right"]:
					_check_foot(skeleton, meshes.front(), side, forward, label)
	preview.free()
	actor.free()

func _check_foot(skeleton: Skeleton3D, body: MeshInstance3D, side: String, forward: Vector3, label: String) -> void:
	var foot := skeleton.find_bone(side + "Foot")
	var toes := skeleton.find_bone(side + "Toes")
	var shin := skeleton.find_bone(side + "LowerLeg")
	if not _check(foot >= 0 and toes >= 0 and shin >= 0, label + " has " + side + " boot joints"):
		return
	var posed_toe := skeleton.get_bone_global_pose(toes).origin - skeleton.get_bone_global_pose(foot).origin
	var heading := Vector3(posed_toe.x, 0.0, posed_toe.z).normalized()
	var measured := _measure_sole(skeleton, body, [foot, toes, shin])
	var detail := "%s/%s sole_tilt=%.2f° faces=%d forward_dot=%.3f" % [label, side, measured.tilt_deg, measured.faces, heading.dot(forward)]
	_check(heading.dot(forward) >= 0.999 and measured.faces >= 10 and measured.tilt_deg <= MAX_SOLE_TILT_DEG, detail)

# Reconstruct the visible skin on the CPU. Select underside triangles by
# their rest-frame surface direction and ankle-relative position; preserve
# that same triangle selection for the posed measurement.
func _measure_sole(skeleton: Skeleton3D, body: MeshInstance3D, boot_bones: Array[int]) -> Dictionary:
	var binds: Array[int] = []
	var rests: Array[Transform3D] = []
	var poses: Array[Transform3D] = []
	for i in body.skin.get_bind_count():
		var bone_name := body.skin.get_bind_name(i)
		var bone := body.skin.get_bind_bone(i) if bone_name.is_empty() else skeleton.find_bone(bone_name)
		if bone < 0: return {"tilt_deg": 180.0, "faces": 0}
		binds.append(bone)
		var inverse_bind := body.skin.get_bind_pose(i)
		rests.append(skeleton.get_bone_global_rest(bone) * inverse_bind)
		poses.append(skeleton.get_bone_global_pose(bone) * inverse_bind)
	var ankle_height := skeleton.get_bone_global_rest(boot_bones[0]).origin.y
	var sole_normal := Vector3.ZERO
	var faces := 0
	for i in body.mesh.get_surface_count():
		var surface := body.mesh.surface_get_arrays(i)
		var points := _skin_boot(surface, boot_bones, binds, rests, poses, ankle_height)
		var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		for j in range(0, indices.size() - 2, 3):
			var a: PackedVector3Array = points.get(indices[j], PackedVector3Array())
			var b: PackedVector3Array = points.get(indices[j + 1], PackedVector3Array())
			var c: PackedVector3Array = points.get(indices[j + 2], PackedVector3Array())
			if a.is_empty() or b.is_empty() or c.is_empty() or (a[0].y + b[0].y + c[0].y) / 3.0 >= ankle_height - 0.02: continue
			var face := (b[0] - a[0]).cross(c[0] - a[0])
			var winding := signf(face.dot(a[2] + b[2] + c[2]))
			if face.normalized().y * winding >= -0.66: continue
			sole_normal += (b[1] - a[1]).cross(c[1] - a[1]) * winding
			faces += 1
	return {"tilt_deg": rad_to_deg(sole_normal.angle_to(Vector3.DOWN)) if not sole_normal.is_zero_approx() else 180.0, "faces": faces}

func _skin_boot(surface: Array, boot_bones: Array[int], binds: Array[int], rests: Array[Transform3D], poses: Array[Transform3D], ankle_height: float) -> Dictionary:
	var output := {}
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = surface[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	@warning_ignore("integer_division")
	var stride := indices.size() / vertices.size()
	for i in vertices.size():
		var influence := 0.0
		for j in range(i * stride, (i + 1) * stride):
			if binds[indices[j]] in boot_bones: influence += weights[j]
		if influence <= 0.8: continue
		var rest := Vector3.ZERO
		var pose := Vector3.ZERO
		var normal := Vector3.ZERO
		for j in range(i * stride, (i + 1) * stride):
			var weight := weights[j]
			if weight <= 0.0: continue
			var bind := indices[j]
			rest += (rests[bind] * vertices[i]) * weight
			pose += (poses[bind] * vertices[i]) * weight
			normal += (rests[bind].basis * normals[i]) * weight
		if rest.y < ankle_height + 0.05:
			output[i] = PackedVector3Array([rest, pose, normal.normalized()])
	return output

func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok: _failures += 1
	print("PASS " if ok else "FAIL ", message)
	return ok

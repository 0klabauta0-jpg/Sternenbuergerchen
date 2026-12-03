extends RefCounted

# Reconstruct the visible skin on the CPU. Select underside triangles by
# their rest-frame surface direction and ankle-relative position; preserve
# that same triangle selection for the posed measurement.
static func measure(skeleton: Skeleton3D, body: MeshInstance3D, boot_bones: Array[int]) -> Dictionary:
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
	var sole_points := PackedVector3Array()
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
			for point in [a[1], b[1], c[1]]:
				sole_points.append(skeleton.global_transform * Vector3(point))
	return {"tilt_deg": rad_to_deg(sole_normal.angle_to(Vector3.DOWN)) if not sole_normal.is_zero_approx() else 180.0, "faces": faces, "points": sole_points}

static func _skin_boot(surface: Array, boot_bones: Array[int], binds: Array[int], rests: Array[Transform3D], poses: Array[Transform3D], ankle_height: float) -> Dictionary:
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

extends RefCounted

const RIG := preload("res://scripts/tests/figur_retarget_tools.gd")
const SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const GRASPING_DIGITS := ["Middle", "Ring", "Little"]


## Distance from skinned finger vertices to the real grip triangles. The grip
## slice separates the handle from the trigger guard, receiver and stock.
static func distances_mm(skeleton: Skeleton3D, skin: MeshInstance3D, weapon: Node3D, weapon_mesh: MeshInstance3D) -> Dictionary:
	var hand := skeleton.find_bone("RightHand")
	if hand < 0:
		return {}
	var weapon_world := skeleton.global_transform * skeleton.get_bone_global_pose(hand) * weapon.transform
	var mesh_local := weapon.global_transform.affine_inverse() * weapon_mesh.global_transform
	var compact := String(weapon.name).ends_with("waffe_kompakt_01")
	var center := Vector3(0, 0.138, 0.205) if compact else Vector3(0, 0.117, 0.190)
	var faces := weapon_mesh.mesh.get_faces()
	var grip_triangles := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var a := mesh_local * faces[i]
		var b := mesh_local * faces[i + 1]
		var c := mesh_local * faces[i + 2]
		var mid := (a + b + c) / 3.0
		var axis_z := center.z - 0.58 * (mid.y - center.y)
		if mid.y > center.y - 0.10 and mid.y < center.y + 0.036 and absf(mid.z - axis_z) < 0.058:
			grip_triangles.append(a)
			grip_triangles.append(b)
			grip_triangles.append(c)
	if grip_triangles.is_empty():
		return {}

	var arrays := skin.mesh.surface_get_arrays(0)
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var vertices := RIG.skin_vertices(skin, skeleton)
	var stride := joints.size() / vertices.size()
	var digit_bindings := {}
	for index in skin.skin.get_bind_count():
		var name := String(skin.skin.get_bind_name(index))
		if name.is_empty():
			name = skeleton.get_bone_name(skin.skin.get_bind_bone(index))
		for digit: String in GRASPING_DIGITS:
			if name == "Right" + digit + "Distal" or name == "Right" + digit + "Intermediate":
				digit_bindings[index] = digit
	var to_weapon := weapon_world.affine_inverse() * skeleton.global_transform
	var scale := weapon_world.basis.get_scale().x * 1000.0 / SCALE.UNITS_PER_METER
	var result := {}
	for index in vertices.size():
		var digit := ""
		var influence := 0.35
		for fraction in range(index * stride, (index + 1) * stride):
			var binding := joints[fraction]
			if weights[fraction] > influence and digit_bindings.has(binding):
				digit = digit_bindings[binding]
				influence = weights[fraction]
		if digit.is_empty():
			continue
		var point := to_weapon * vertices[index]
		var best := INF
		for i in range(0, grip_triangles.size(), 3):
			best = minf(best, _triangle_distance_squared(point, grip_triangles[i], grip_triangles[i + 1], grip_triangles[i + 2]))
		result[digit] = minf(result.get(digit, INF), sqrt(best) * scale)
	return result


static func _triangle_distance_squared(point: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var normal := (b - a).cross(c - a)
	var length_squared := normal.length_squared()
	if length_squared > 1e-11:
		var projected := point - normal * ((point - a).dot(normal) / length_squared)
		if (b - a).cross(projected - a).dot(normal) >= 0.0 and (c - b).cross(projected - b).dot(normal) >= 0.0 and (a - c).cross(projected - c).dot(normal) >= 0.0:
			return point.distance_squared_to(projected)
	return minf(point.distance_squared_to(Geometry3D.get_closest_point_to_segment(point, a, b)),
		minf(point.distance_squared_to(Geometry3D.get_closest_point_to_segment(point, b, c)),
			point.distance_squared_to(Geometry3D.get_closest_point_to_segment(point, c, a))))

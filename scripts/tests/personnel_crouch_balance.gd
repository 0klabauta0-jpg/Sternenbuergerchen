extends RefCounted
## Estimates static balance on a horizontal floor using the skinned boot
## surfaces and coarse body segment masses. No gameplay or physics state.

const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const CONTACT_BAND_M := 0.012


static func support_margins(skeleton: Skeleton3D, left: PackedVector3Array, right: PackedVector3Array) -> Vector2:
	var points := PackedVector2Array()
	for sole in [left, right]:
		_append_near_floor(points, sole)
	var outline := Geometry2D.convex_hull(points)
	if outline.size() < 4:
		return Vector2(-INF, -INF)
	var center := _estimate_center_of_mass(skeleton)
	var back := -skeleton.global_basis.z.normalized()
	var pack := _bone(skeleton, "Chest") + back * 0.16 * SCALE.UNITS_PER_METER
	return Vector2(_signed_margin(outline, center), _signed_margin(outline, center.lerp(pack, 0.12))) / SCALE.UNITS_PER_METER


## The union starts from triangles clipped to the contact band. It avoids
## counting the lifted rear heel as part of the footprint.
static func _append_near_floor(output: PackedVector2Array, points: PackedVector3Array) -> void:
	var limit := CONTACT_BAND_M * SCALE.UNITS_PER_METER
	for i in range(0, points.size(), 3):
		for j in 3:
			var from := points[i + j]
			var to := points[i + (j + 1) % 3]
			if from.y <= limit:
				output.append(Vector2(from.x, from.z))
			if (from.y <= limit) != (to.y <= limit):
				var crossing := from.lerp(to, (limit - from.y) / (to.y - from.y))
				output.append(Vector2(crossing.x, crossing.z))


static func _signed_margin(outline: PackedVector2Array, center: Vector3) -> float:
	var point := Vector2(center.x, center.z)
	var distance := INF
	for i in range(outline.size() - 1):
		var closest := Geometry2D.get_closest_point_to_segment(point, outline[i], outline[i + 1])
		distance = minf(distance, point.distance_to(closest))
	return distance if Geometry2D.is_point_in_polygon(point, outline) else -distance


## Approximate proportions over the skeleton, including 49% torso/pelvis,
## 9% head, 32% legs, and 10% arms. These are screening weights for the pose.
static func _estimate_center_of_mass(skeleton: Skeleton3D) -> Vector3:
	var center := _bone(skeleton, "Hips").lerp(_bone(skeleton, "Neck"), 0.51) * 0.49
	center += _bone(skeleton, "Neck").lerp(_bone(skeleton, "Head"), 0.85) * 0.09
	for side: String in ["Left", "Right"]:
		var knee := _bone(skeleton, side + "LowerLeg")
		var ankle := _bone(skeleton, side + "Foot")
		var elbow := _bone(skeleton, side + "LowerArm")
		var wrist := _bone(skeleton, side + "Hand")
		center += _bone(skeleton, side + "UpperLeg").lerp(knee, 0.43) * 0.10
		center += knee.lerp(ankle, 0.43) * 0.045
		center += ankle.lerp(_bone(skeleton, side + "Toes"), 0.45) * 0.015
		center += _bone(skeleton, side + "UpperArm").lerp(elbow, 0.45) * 0.026
		center += elbow.lerp(wrist, 0.42) * 0.017
		center += wrist * 0.007
	return center


static func _bone(skeleton: Skeleton3D, name: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin

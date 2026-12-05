extends RefCounted

const TEST_UNIT = preload("res://scripts/npc/test_unit.gd")
const CAT = preload("res://scripts/terrain/personnel_model_catalog.gd")

static func spawn(parent: Node3D, view: Node, armor: String, origin: Vector3, factor: float, heading: float) -> AABB:
	var actor := TEST_UNIT.new()
	actor.unit_id = "massprobe_" + armor
	actor.display_name = armor
	actor.team_id = "team_alpha"
	actor.armor_id = armor
	actor.weapon_1_id = "rifle"
	var proxy: Node3D = view.call("_create_unit_proxy", actor)
	actor.free()
	assert(proxy.get_meta("unit_model_family", "") == CAT.FAMILY)
	assert(proxy.get_meta("unit_model_armor_id", "") == armor)
	parent.add_child(proxy)
	proxy.position = origin
	proxy.rotation.y = heading
	var model_root := proxy.find_child("UnitModel_*", false, false) as Node3D
	model_root.scale *= factor / CAT.FIELD_SCALE.FACTOR
	for i in 8:
		view.call("_update_unit_visual_animation", proxy, false, false, 0.05, "lowered", "idle")
	var player: AnimationPlayer = view.call("_find_unit_visual_animation_player", proxy)
	assert(player != null and not player.current_animation.is_empty())
	player.seek(player.current_animation_length * 0.2, true)
	player.pause()
	var body := posed_bounds(proxy)
	# Die unterste tatsÃ¤chlich verformte Stiefelsohle steht auf der Zelle.
	model_root.position.y -= body.position.y
	body.position.y = 0.0
	return body


static func posed_bounds(proxy: Node3D) -> AABB:
	var skeleton: Skeleton3D = proxy.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.force_update_all_bone_transforms()
	var found := false
	var body := AABB()
	for part: MeshInstance3D in proxy.find_children("*", "MeshInstance3D", true, false):
		if part.skin == null or part.get_node_or_null(part.skeleton) != skeleton:
			continue
		var palette: Array[Transform3D] = []
		for slot in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(slot)
			if part.skin.get_bind_name(slot) != &"":
				bone = skeleton.find_bone(part.skin.get_bind_name(slot))
			assert(bone >= 0)
			palette.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * part.skin.get_bind_pose(slot))
		for surface in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var stride := floori(float(bones.size()) / points.size())
			for i in points.size():
				var pos := Vector3.ZERO
				var total := 0.0
				for j in stride:
					var index := i * stride + j
					if weights[index] > 0.0:
						pos += (palette[bones[index]] * points[i]) * weights[index]
						total += weights[index]
				if total <= 0.0:
					continue
				pos = pos / total - proxy.position
				body = body.expand(pos) if found else AABB(pos, Vector3.ZERO)
				found = true
	assert(found)
	return body

extends SceneTree
# Mess-Skript (kopflos): Spurpfade der Bibliotheksclips, Anwenden eines Clips auf den Soldaten, Posenvergleich.
# Start: godot_console.exe --headless --path . -s scripts/tests/figur_retarget_pose_probe.gd

const SOLDAT := "res://art/figuren_test_20261128/soldat_test_01.glb"
const UAL1 := "res://art/figuren_test_20261128/animationen/UAL1.glb"
const CLIPS := ["A_TPose", "Idle", "Walk", "Sprint", "Crouch_Idle", "Pistol_Idle", "Pistol_Shoot", "Death01", "Sitting_Idle"]


func _init() -> void:
	var lib_res: Resource = load(UAL1)
	print("UAL1 type=%s" % lib_res.get_class())
	var lib_player := AnimationPlayer.new()
	lib_player.add_animation_library("", lib_res as AnimationLibrary)
	var walk: Animation = lib_player.get_animation("Walk")
	print("WALK tracks=%d len=%.3f loop=%d" % [walk.get_track_count(), walk.length, walk.loop_mode])
	for i in min(walk.get_track_count(), 8):
		print("  TRACK %d type=%d path=%s keys=%d" % [i, walk.track_get_type(i), str(walk.track_get_path(i)), walk.track_get_key_count(i)])
	var pos_tracks := 0
	var rot_tracks := 0
	for i in walk.get_track_count():
		if walk.track_get_type(i) == Animation.TYPE_POSITION_3D:
			pos_tracks += 1
		elif walk.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			rot_tracks += 1
	print("WALK pos_tracks=%d rot_tracks=%d" % [pos_tracks, rot_tracks])
	for cn in ["Idle", "Walk", "Sprint", "Jog_Fwd", "Roll", "Death01", "Pistol_Shoot", "Crouch_Fwd"]:
		var an: Animation = lib_player.get_animation(cn)
		for t in an.get_track_count():
			if an.track_get_type(t) == Animation.TYPE_POSITION_3D:
				var p0: Vector3 = an.position_track_interpolate(t, 0.0)
				var p1: Vector3 = an.position_track_interpolate(t, an.length)
				var pm: Vector3 = an.position_track_interpolate(t, an.length * 0.5)
				print("HIPSPOS %s %s len=%.2f p0=%s pmid=%s p1=%s" % [cn, str(an.track_get_path(t)), an.length, _v(p0), _v(pm), _v(p1)])

	var soldat: Node3D = (load(SOLDAT) as PackedScene).instantiate()
	root.add_child(soldat)
	await process_frame
	var sk: Skeleton3D = soldat.find_children("*", "Skeleton3D", true, false)[0]
	print("SOLDAT skeleton path=%s unique=%s owner=%s" % [soldat.get_path_to(sk), str(sk.unique_name_in_owner), str(sk.owner)])
	# Rest-Hoehe
	sk.reset_bone_poses()
	var rest_head: Vector3 = _bone_pos(sk, "Head")
	var rest_foot: float = minf(_bone_pos(sk, "LeftFoot").y, _bone_pos(sk, "RightFoot").y)
	print("SOLDAT rest head_y=%.3f foot_y=%.3f" % [rest_head.y, rest_foot])
	var mi: MeshInstance3D = null
	for m in soldat.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).skin != null:
			mi = m
			break
	var rest_v := PackedVector3Array()
	if mi != null:
		rest_v = _skin(mi, sk)
		var bb := AABB(rest_v[0], Vector3.ZERO)
		for v in rest_v:
			bb = bb.expand(v)
		print("SOLDAT mesh=%s verts=%d rest_skinned_aabb=%s" % [mi.name, rest_v.size(), str(bb)])
	for cn in CLIPS:
		if not lib_player.has_animation(cn):
			print("CLIP_MISSING %s" % cn)
			continue
		var a: Animation = lib_player.get_animation(cn)
		var pl := AnimationPlayer.new()
		soldat.add_child(pl)
		var lib := AnimationLibrary.new()
		lib.add_animation("c", a.duplicate(true))
		pl.add_animation_library("", lib)
		pl.root_node = pl.get_path_to(soldat)
		pl.play("c")
		await process_frame
		pl.seek(a.length * 0.5, true)
		await process_frame
		var ok_ual := _check(sk, "soldat")
		print("POSE %s len=%.2f head=%s hand_r=%s foot_l=%s foot_r=%s %s" % [cn, a.length, _v(_bone_pos(sk, "Head")), _v(_bone_pos(sk, "RightHand")), _v(_bone_pos(sk, "LeftFoot")), _v(_bone_pos(sk, "RightFoot")), ok_ual])
		if mi != null:
			print("MESHSTRETCH %s %s" % [cn, _stretch(mi, rest_v, _skin(mi, sk))])
		pl.queue_free()
	quit()


# Haut-Vertices im Skelettraum (CPU-Skinning, 4 oder 8 Einfluesse je Vertex)
func _skin(mi: MeshInstance3D, sk: Skeleton3D) -> PackedVector3Array:
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / maxi(verts.size(), 1)
	var skin: Skin = mi.skin
	var bone_of_bind: Array = []
	for b in skin.get_bind_count():
		var bi: int = skin.get_bind_bone(b)
		if bi < 0:
			bi = sk.find_bone(skin.get_bind_name(b))
		bone_of_bind.append(bi)
	var out := PackedVector3Array()
	out.resize(verts.size())
	for i in verts.size():
		var p := Vector3.ZERO
		for k in per:
			var w: float = weights[i * per + k]
			if w <= 0.0:
				continue
			var bind_idx: int = bones[i * per + k]
			var bi: int = bone_of_bind[bind_idx]
			var xf: Transform3D = sk.get_bone_global_pose(bi) * skin.get_bind_pose(bind_idx)
			p += w * (xf * verts[i])
		out[i] = p
	return out


# Kantenstreckung gegen Ruheform: Quantile + Zaehler extremer Kanten
func _stretch(mi: MeshInstance3D, rest_v: PackedVector3Array, pose_v: PackedVector3Array) -> String:
	var idx: PackedInt32Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var ratios: Array = []
	var i := 0
	while i + 2 < idx.size():
		for e in [[idx[i], idx[i + 1]], [idx[i + 1], idx[i + 2]]]:
			var lr: float = rest_v[e[0]].distance_to(rest_v[e[1]])
			if lr > 0.0005:
				ratios.append(pose_v[e[0]].distance_to(pose_v[e[1]]) / lr)
		i += 3
	ratios.sort()
	var n := ratios.size()
	var big := 0
	for r in ratios:
		if r > 2.5:
			big += 1
	return "edges=%d p50=%.2f p99=%.2f max=%.2f over2.5=%d" % [n, ratios[n / 2], ratios[int(n * 0.99)], ratios[n - 1], big]


func _v(v: Vector3) -> String:
	return "(%.2f,%.2f,%.2f)" % [v.x, v.y, v.z]


func _bone_pos(sk: Skeleton3D, bone: String) -> Vector3:
	var i := sk.find_bone(bone)
	if i < 0:
		return Vector3.INF
	return (sk.global_transform * sk.get_bone_global_pose(i)).origin


func _check(sk: Skeleton3D, _label: String) -> String:
	# Knochenlaengen gegen Ruhepose: Abweichung > 5 % = Verzerrung
	var worst := 0.0
	var worst_name := ""
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		if p < 0:
			continue
		var cur := (sk.get_bone_global_pose(i).origin - sk.get_bone_global_pose(p).origin).length()
		var rest := (sk.get_bone_global_rest(i).origin - sk.get_bone_global_rest(p).origin).length()
		if rest > 0.005:
			var d := absf(cur - rest) / rest
			if d > worst:
				worst = d
				worst_name = sk.get_bone_name(i)
	return "max_bone_len_dev=%.3f(%s)" % [worst, worst_name]

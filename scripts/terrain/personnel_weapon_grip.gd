extends RefCounted
## Calibrated right-hand poses for the two measured Tripo weapons. Gameplay
## continues to use the normal equipment and facing owners.
const PROFILE_PATH := "res://data/visual/personnel_weapon_grip.json"
const WEAPONS := {
	"res://art/waffen_tripo_20261128/waffe_kompakt_01.glb": "pistol",
	"res://art/waffen_tripo_20261128/waffe_gewehr_01.glb": "rifle",
}
const HAND := &"RightHand"
static var _profiles: Variant = null


static func profile_for(entry: Dictionary) -> Dictionary:
	if bool(entry.get("weapon_visual_disabled", false)):
		return {}
	var weapon: String = WEAPONS.get(entry.get("blaster_path", ""), "")
	if weapon.is_empty():
		return {}
	if _profiles == null:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
		_profiles = parsed if parsed is Dictionary else {}
	var armor: Dictionary = _profiles.get(entry.get("model_armor_id", ""), {})
	return armor.get(weapon, {})


static func apply_preview(skeleton: Skeleton3D, profile: Dictionary) -> void:
	var hand := skeleton.find_bone(HAND)
	if hand < 0:
		return
	var wrist := skeleton.get_bone_pose_rotation(hand) * _rotation(profile.hand_delta)
	skeleton.set_bone_pose_rotation(hand, wrist.normalized())
	for name: String in profile.fingers:
		var finger := skeleton.find_bone(name)
		if finger >= 0:
			skeleton.set_bone_pose_rotation(finger, _rotation(profile.fingers[name]))
	skeleton.force_update_all_bone_transforms()
	var socket := skeleton.get_node_or_null("RightHandSocket") as BoneAttachment3D
	if socket != null and socket.bone_name == HAND:
		# The static viewport stops processing after the pose is prepared.
		socket.transform = skeleton.get_bone_global_pose(hand)


static func bake(library: AnimationLibrary, skeleton: Skeleton3D, profile: Dictionary) -> void:
	var hand := skeleton.find_bone(HAND)
	if hand < 0:
		return
	var offset := _rotation(profile.hand_delta)
	var rest := skeleton.get_bone_rest(hand).basis.get_rotation_quaternion()
	var fingers := {}
	for name: String in profile.fingers:
		fingers[name] = _rotation(profile.fingers[name])
	for clip_name in library.get_animation_list():
		var clip := library.get_animation(clip_name)
		var wrist := _track(clip, HAND)
		if clip.track_get_key_count(wrist) == 0:
			clip.rotation_track_insert_key(wrist, 0.0, (rest * offset).normalized())
		else:
			for index in clip.track_get_key_count(wrist):
				var rotation: Quaternion = clip.track_get_key_value(wrist, index)
				clip.track_set_key_value(wrist, index, (rotation * offset).normalized())
		for name: String in fingers:
			var path := _bone_path(name)
			var source := clip.find_track(path, Animation.TYPE_ROTATION_3D)
			if source >= 0:
				clip.remove_track(source)
			var track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, path)
			clip.rotation_track_insert_key(track, 0.0, fingers[name])


static func _track(clip: Animation, bone: StringName) -> int:
	var path := _bone_path(bone)
	var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
	if track < 0:
		track = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, path)
	return track


static func _bone_path(bone: StringName) -> NodePath:
	return NodePath("%GeneralSkeleton:" + String(bone))


static func _rotation(values: Array) -> Quaternion:
	return Quaternion(float(values[0]), float(values[1]), float(values[2]), float(values[3])).normalized()

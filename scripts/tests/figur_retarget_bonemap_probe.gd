extends SceneTree
# Erzeugt die zwei BoneMap-Ressourcen (Tripo/Mixamo-Soldat, Quaternius UAL) mit SkeletonProfileHumanoid
# und schreibt zusaetzlich die Inline-Textform fuer die .import-Dateien nach SB_CAPTURE_OUT (falls gesetzt).
# Start: godot_console.exe --headless --path . -s scripts/tests/figur_retarget_bonemap_probe.gd

const OUT_SOLDAT := "res://art/figuren_test_20261128/bonemap_tripo_soldat.tres"
const OUT_UAL := "res://art/figuren_test_20261128/bonemap_quaternius_ual.tres"

# Profilknochen -> Knochenname im Modell (Quelle: Rohlisting der GLBs, 28.11.)
const SOLDAT_MAP := {
	"Hips": "mixamorig_Hips",
	"Spine": "mixamorig_Spine", "Chest": "mixamorig_Spine1", "UpperChest": "mixamorig_Spine2",
	"Neck": "mixamorig_Neck", "Head": "mixamorig_Head",
	"LeftShoulder": "mixamorig_LeftShoulder", "LeftUpperArm": "mixamorig_LeftArm",
	"LeftLowerArm": "mixamorig_LeftForeArm", "LeftHand": "mixamorig_LeftHand",
	"RightShoulder": "mixamorig_RightShoulder", "RightUpperArm": "mixamorig_RightArm",
	"RightLowerArm": "mixamorig_RightForeArm", "RightHand": "mixamorig_RightHand",
	"LeftUpperLeg": "mixamorig_LeftUpLeg", "LeftLowerLeg": "mixamorig_LeftLeg",
	"LeftFoot": "mixamorig_LeftFoot", "LeftToes": "mixamorig_LeftToeBase",
	"RightUpperLeg": "mixamorig_RightUpLeg", "RightLowerLeg": "mixamorig_RightLeg",
	"RightFoot": "mixamorig_RightFoot", "RightToes": "mixamorig_RightToeBase",
}
const SOLDAT_FINGERS := {
	"ThumbMetacarpal": "Thumb1", "ThumbProximal": "Thumb2", "ThumbDistal": "Thumb3",
	"IndexProximal": "Index1", "IndexIntermediate": "Index2", "IndexDistal": "Index3",
	"MiddleProximal": "Middle1", "MiddleIntermediate": "Middle2", "MiddleDistal": "Middle3",
	"RingProximal": "Ring1", "RingIntermediate": "Ring2", "RingDistal": "Ring3",
	"LittleProximal": "Pinky1", "LittleIntermediate": "Pinky2", "LittleDistal": "Pinky3",
}
const UAL_MAP := {
	"Root": "root", "Hips": "pelvis",
	"Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03",
	"Neck": "neck_01", "Head": "Head",
	"LeftShoulder": "clavicle_l", "LeftUpperArm": "upperarm_l", "LeftLowerArm": "lowerarm_l", "LeftHand": "hand_l",
	"RightShoulder": "clavicle_r", "RightUpperArm": "upperarm_r", "RightLowerArm": "lowerarm_r", "RightHand": "hand_r",
	"LeftUpperLeg": "thigh_l", "LeftLowerLeg": "calf_l", "LeftFoot": "foot_l", "LeftToes": "ball_l",
	"RightUpperLeg": "thigh_r", "RightLowerLeg": "calf_r", "RightFoot": "foot_r", "RightToes": "ball_r",
}
const UAL_FINGERS := {
	"ThumbMetacarpal": "thumb_01", "ThumbProximal": "thumb_02", "ThumbDistal": "thumb_03",
	"IndexProximal": "index_01", "IndexIntermediate": "index_02", "IndexDistal": "index_03",
	"MiddleProximal": "middle_01", "MiddleIntermediate": "middle_02", "MiddleDistal": "middle_03",
	"RingProximal": "ring_01", "RingIntermediate": "ring_02", "RingDistal": "ring_03",
	"LittleProximal": "pinky_01", "LittleIntermediate": "pinky_02", "LittleDistal": "pinky_03",
}


func _build(base: Dictionary, fingers: Dictionary, soldat: bool) -> BoneMap:
	var bm := BoneMap.new()
	bm.profile = SkeletonProfileHumanoid.new()
	for k in base.keys():
		bm.set_skeleton_bone_name(StringName(k), StringName(base[k]))
	for side in ["Left", "Right"]:
		for pk in fingers.keys():
			var tail: String = fingers[pk]
			var name_in_model: String
			if soldat:
				name_in_model = "mixamorig_%sHand%s" % [side, tail]
			else:
				name_in_model = "%s_%s" % [tail, side.substr(0, 1).to_lower()]
			bm.set_skeleton_bone_name(StringName(side + pk), StringName(name_in_model))
	return bm


func _init() -> void:
	var bm_s := _build(SOLDAT_MAP, SOLDAT_FINGERS, true)
	var bm_u := _build(UAL_MAP, UAL_FINGERS, false)
	print("SAVE soldat=%d ual=%d" % [ResourceSaver.save(bm_s, OUT_SOLDAT), ResourceSaver.save(bm_u, OUT_UAL)])
	var prof: SkeletonProfile = bm_s.profile
	var miss_s: Array = []
	var miss_u: Array = []
	for i in prof.bone_size:
		var pn: StringName = prof.get_bone_name(i)
		if bm_s.get_skeleton_bone_name(pn) == &"":
			miss_s.append(String(pn))
		if bm_u.get_skeleton_bone_name(pn) == &"":
			miss_u.append(String(pn))
	var out_dir := OS.get_environment("SB_CAPTURE_OUT")
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		for pair in [["soldat", bm_s], ["ual", bm_u]]:
			var f := FileAccess.open(out_dir.path_join("inline_%s.txt" % pair[0]), FileAccess.WRITE)
			f.store_string(var_to_str(pair[1]))
			f.close()
	print("PROFILE bones=%d" % prof.bone_size)
	print("UNMAPPED_SOLDAT %s" % str(miss_s))
	print("UNMAPPED_UAL %s" % str(miss_u))
	quit()

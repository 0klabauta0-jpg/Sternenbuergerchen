extends SceneTree

const MODELS := preload("res://scripts/terrain/personnel_model_catalog.gd")
const FIGURE := preload("res://scripts/terrain/personnel_figure_builder.gd")
const RIG := preload("res://scripts/tests/figur_retarget_tools.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var config := MODELS.load_config()
	var libraries: Dictionary = config.animation_libraries.merged(config.rifle_animation_libraries)
	var total := 0
	for armor: String in MODELS.ARMOR_IDS:
		var scene := load(config.models[armor].path) as PackedScene
		if scene == null:
			_report_failure(armor + " model import is missing")
			continue
		var figure := Node3D.new()
		root.add_child(figure)
		var model := scene.instantiate() as Node3D
		figure.add_child(model)
		var skeleton := RIG.first_skeleton(model)
		if skeleton == null:
			_report_failure(armor + " skeleton is missing")
			figure.free()
			continue
		if not _rest_anatomy_matches_forward(skeleton):
			_report_failure(armor + " imported pelvis or shoulders face away from the humanoid forward axis")
		var skinned := model.find_children("*", "MeshInstance3D", true, false).filter(
			func(part: MeshInstance3D) -> bool: return part.skin != null and part.get_node_or_null(part.skeleton) == skeleton)
		if skinned.is_empty():
			_report_failure(armor + " skin is missing")
			figure.free()
			continue
		var player := FIGURE.attach_player(figure, model, AnimationLibrary.new(), true)
		for key: String in libraries:
			var library := load(libraries[key]) as AnimationLibrary
			if library == null or library.get_animation_list().is_empty():
				_report_failure(armor + " " + key + " library is missing or empty")
				continue
			player.add_animation_library(key, library)
		for key: String in player.get_animation_library_list():
			if key.is_empty():
				continue
			var library := player.get_animation_library(key)
			var passed := 0
			for name: String in library.get_animation_list():
				var animation := library.get_animation(name)
				var qualified_name := key + "/" + name
				if not _tracks_bind(model, skeleton, animation) or not _sample_pose(player, skeleton, skinned[0], qualified_name):
					_report_failure(armor + " " + qualified_name + " cannot be bound and sampled")
					continue
				passed += 1
			print("PERSONNEL_CLIPS armor=", armor, " library=", key, " sampled=", passed, "/", library.get_animation_list().size())
			total += passed
		figure.free()
	print("PERSONNEL_CLIP_MATRIX sampled=", total, " failed=", _failures)
	quit(0 if total > 0 and _failures == 0 else 1)


func _rest_anatomy_matches_forward(skeleton: Skeleton3D) -> bool:
	for pair: String in ["UpperLeg", "Shoulder"]:
		var left := skeleton.find_bone("Left" + pair)
		var right := skeleton.find_bone("Right" + pair)
		if left < 0 or right < 0:
			return false
		var lateral := skeleton.get_bone_global_rest(left).origin - skeleton.get_bone_global_rest(right).origin
		var forward := (skeleton.global_basis * lateral.cross(Vector3.UP)).slide(Vector3.UP).normalized()
		if forward.dot(Vector3.BACK) < 0.98:
			return false
	return true


func _tracks_bind(model: Node3D, skeleton: Skeleton3D, animation: Animation) -> bool:
	if animation == null or not is_finite(animation.length) or animation.length <= 0.0 or animation.get_track_count() == 0:
		return false
	var tracks_hips := false
	for index in animation.get_track_count():
		var path := animation.track_get_path(index)
		if path.get_subname_count() != 1 or model.get_node_or_null(NodePath(path.get_concatenated_names())) != skeleton:
			return false
		var bone := path.get_subname(0)
		if skeleton.find_bone(bone) < 0 or animation.track_get_key_count(index) == 0:
			return false
		tracks_hips = tracks_hips or bone == &"Hips"
	return tracks_hips


func _sample_pose(player: AnimationPlayer, skeleton: Skeleton3D, skin: MeshInstance3D, name: String) -> bool:
	player.stop(true)
	skeleton.reset_bone_poses()
	player.play(name, 0.0)
	player.advance(0.0)
	for phase: float in [0.0, 0.5, 0.875]:
		player.seek(player.current_animation_length * phase, true)
		skeleton.force_update_all_bone_transforms()
		for bone in skeleton.get_bone_count():
			if not skeleton.get_bone_global_pose(bone).is_finite():
				return false
		if phase == 0.5:
			var vertices := RIG.skin_vertices(skin, skeleton)
			if vertices.is_empty():
				return false
			for vertex in vertices:
				if not vertex.is_finite():
					return false
	return true


func _report_failure(message: String) -> void:
	_failures += 1
	print("FAIL ", message)

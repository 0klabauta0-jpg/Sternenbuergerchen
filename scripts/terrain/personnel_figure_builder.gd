extends RefCounted
## Gemeinsamer Figurenbaustein (Paket D5, 01.12.2026): baut die Tripo-Soldaten aus dem Katalog
## (personnel_model_catalog.gd, data/visual/personnel_tripo_soldiers.json) fuer die Einsatz-Ansicht UND die 3D-Basis.
## Hier liegen: Fussboden-/Mitte-Ausrichtung des Modells, Modellwurzel (Massstab + Drehung), Zuschneiden der Clips
## (Schleife, Name, Zielhaltung), AnimationPlayer und der fertige Basis-Weg build_figure().
## Bleibt Darstellung: keine Spielregeln, kein Speicherformat. Modelle, Clips und Bibliotheken werden einmal je Sitzung
## geladen und zwischengespeichert (mehrere Figuren in der Basis laden nichts neu).
const MODELS = preload("res://scripts/terrain/personnel_model_catalog.gd")
const FIELD_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const DEATH_CLIP: String = "death"
const AIM_POSE_CLIP: String = "shoot"
const BASE_CLIPS: PackedStringArray = ["idle", "walk", "run"]

static var _libraries: Dictionary = {}
static var _blend_support_by_model: Dictionary = {}


class BootSample:
	var bone_indices := PackedInt32Array()
	var bone_points := PackedVector3Array()
	var weights := PackedFloat32Array()


## Nur fuer Pruefer.
static func reset_cache() -> void:
	_libraries.clear()
	_blend_support_by_model.clear()


# ------------------------------------------------------------------ Modell

## Stellt das Modell mit den Fuessen auf y = 0 und in die Mitte (x/z) der sichtbaren Netze (Bindepose).
static func floor_and_center(model_instance: Node3D) -> void:
	var bounds: Dictionary = local_visual_bounds(model_instance)
	if bool(bounds.get("valid", false)):
		var min_value: Vector3 = Vector3(bounds.get("min", Vector3.ZERO))
		var max_value: Vector3 = Vector3(bounds.get("max", Vector3.ZERO))
		var center: Vector3 = (min_value + max_value) * 0.5
		model_instance.position = Vector3(-center.x, -min_value.y, -center.z)


static func local_visual_bounds(node: Node3D) -> Dictionary:
	var bounds: Dictionary = {"valid": false, "min": Vector3.ZERO, "max": Vector3.ZERO}
	accumulate_bounds(node, Transform3D.IDENTITY, bounds)
	return bounds


static func accumulate_bounds(node: Node, parent_transform: Transform3D, bounds: Dictionary) -> void:
	var current_transform := parent_transform
	var node_3d := node as Node3D
	if node_3d != null:
		current_transform = parent_transform * node_3d.transform
	var mesh_instance := node as MeshInstance3D
	if mesh_instance != null and mesh_instance.mesh != null:
		merge_transformed_aabb(bounds, current_transform, mesh_instance.get_aabb())
	for child in node.get_children():
		accumulate_bounds(child, current_transform, bounds)


static func merge_transformed_aabb(bounds: Dictionary, source_transform: Transform3D, aabb: AABB) -> void:
	var corners: Array[Vector3] = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
		aabb.position + Vector3(0.0, aabb.size.y, 0.0),
		aabb.position + Vector3(0.0, 0.0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
		aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
		aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
		aabb.position + aabb.size,
	]
	for corner in corners:
		var transformed_corner: Vector3 = source_transform * corner
		if not bool(bounds.get("valid", false)):
			bounds["valid"] = true
			bounds["min"] = transformed_corner
			bounds["max"] = transformed_corner
			continue
		var min_value: Vector3 = Vector3(bounds.get("min", Vector3.ZERO))
		var max_value: Vector3 = Vector3(bounds.get("max", Vector3.ZERO))
		bounds["min"] = Vector3(minf(min_value.x, transformed_corner.x), minf(min_value.y, transformed_corner.y), minf(min_value.z, transformed_corner.z))
		bounds["max"] = Vector3(maxf(max_value.x, transformed_corner.x), maxf(max_value.y, transformed_corner.y), maxf(max_value.z, transformed_corner.z))


## Modellwurzel: traegt Massstab und Drehung (die Roh-Modelle schauen nach +X, Katalog: 270 Grad).
static func make_model_root(root_name: String, model_scale: float, rotation_y_degrees: float) -> Node3D:
	var model_root := Node3D.new()
	model_root.name = root_name
	model_root.scale = Vector3.ONE * model_scale
	model_root.rotation_degrees.y = rotation_y_degrees
	return model_root


# ------------------------------------------------------------------ Clips und Player

## Macht aus einer Bibliotheks-/Szenen-Animation den Spielclip: Schleife (ausser Tod), Katalogname, Zielhaltung.
## Der Aufrufer reicht eine eigene Kopie herein.
static func finish_clip(animation: Animation, animation_name: String, entry: Dictionary) -> void:
	animation.loop_mode = Animation.LOOP_NONE if animation_name == DEATH_CLIP else Animation.LOOP_LINEAR
	animation.set_meta("unit_animation_catalog_name", animation_name)
	var aim_offsets: Dictionary = Dictionary(entry.get("aim_pose_bone_offsets_degrees", {}))
	if animation_name == AIM_POSE_CLIP and not aim_offsets.is_empty():
		animation.set_meta("unit_aim_pose_bone_offsets", aim_offsets)



## Pose samples use the lowest skinned point in world metres. Bake the offset
## into the visual root track so the existing mixer blends it with the pose.
## Other clips keep their authored anchor. No mesh inspection during animation.
static func apply_field_sole_track(clip: Animation, clip_name: String, anchor: Vector3,
		sole_profile: Dictionary, model_scale: float, surface_lift: float) -> void:
	# A generated aimed gait keeps the legs and timing of its locomotion clip.
	var locomotion := String(clip.get_meta("unit_animation_base_name", ""))
	# The stationary aim uses the lower body of the selected pistol or rifle clip.
	var source := String(clip.get_meta("source_animation_name", ""))
	var samples: Array = sole_profile.get(clip_name, sole_profile.get(locomotion, sole_profile.get(source, [])))
	var target := NodePath(".")
	var track := clip.find_track(target, Animation.TYPE_POSITION_3D)
	if track >= 0:
		return
	track = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(track, target)
	if samples.is_empty():
		clip.position_track_insert_key(track, 0.0, anchor)
		return
	clip.set_meta("unit_grounded_sole_track", clip.loop_mode != Animation.LOOP_NONE)
	# Loops repeat the first sample. One-shot clips include their final held pose.
	var interval_count := samples.size() if clip.loop_mode != Animation.LOOP_NONE else maxi(1, samples.size() - 1)
	for index in range(interval_count + 1):
		var height_m := float(samples[index % samples.size()])
		var offset := -(height_m * FIELD_SCALE.UNITS_PER_METER + surface_lift) / model_scale
		var time := clip.length * float(index) / float(interval_count)
		clip.position_track_insert_key(track, time, anchor + Vector3.UP * offset)


## The stationary crouch uses a hip offset and baked leg rotations fitted to
## the four skinned models. The aimed variant keeps these lower-body tracks.
static func apply_field_crouch_tracks(clip: Animation, tracks: Dictionary, hip_offset: Array) -> void:
	if clip.get_meta("source_animation_name", "") != "ual1/Crouch_Idle":
		return
	# Hips positions in this humanoid clip are normalized by motion scale.
	var hip_track := clip.find_track(NodePath("%GeneralSkeleton:Hips"), Animation.TYPE_POSITION_3D)
	if hip_track >= 0 and hip_offset.size() == 3:
		var offset := Vector3(hip_offset[0], hip_offset[1], hip_offset[2])
		for i in clip.track_get_key_count(hip_track):
			var position: Vector3 = clip.track_get_key_value(hip_track, i)
			clip.track_set_key_value(hip_track, i, position + offset)
	for bone_name: String in tracks:
		var keys: Array = tracks[bone_name]
		if keys.is_empty():
			continue
		var target := NodePath("%GeneralSkeleton:" + bone_name)
		var previous := clip.find_track(target, Animation.TYPE_ROTATION_3D)
		if previous >= 0:
			clip.remove_track(previous)
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, target)
		for i in range(keys.size() + 1):
			var q: Array = keys[i % keys.size()]
			var rotation := Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()
			clip.rotation_track_insert_key(track, clip.length * float(i) / float(keys.size()), rotation)


## Cache a few weighted boot vertices from the imported skin for clip transitions.
static func blend_support_samples(model: Node3D, skeleton: Skeleton3D, vertex_indices: Array) -> Array[BootSample]:
	var key := model.scene_file_path
	if _blend_support_by_model.has(key):
		return _blend_support_by_model[key]
	var samples: Array[BootSample] = []
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.skin == null or mesh.mesh == null or mesh.get_node_or_null(mesh.skeleton) != skeleton or mesh.mesh.get_surface_count() != 1:
			continue
		var surface := mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var binds: PackedInt32Array = surface[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
		var stride := binds.size() / maxi(1, vertices.size())
		for vertex_number in vertex_indices:
			var index := int(vertex_number)
			if index < 0 or index >= vertices.size():
				continue
			var sample := BootSample.new()
			for influence in range(index * stride, (index + 1) * stride):
				if weights[influence] <= 0.0:
					continue
				var bind := binds[influence]
				var bone_name := mesh.skin.get_bind_name(bind)
				var bone := mesh.skin.get_bind_bone(bind) if bone_name.is_empty() else skeleton.find_bone(bone_name)
				if bone >= 0:
					sample.bone_indices.append(bone)
					sample.bone_points.append(mesh.skin.get_bind_pose(bind) * vertices[index])
					sample.weights.append(weights[influence])
			if not sample.weights.is_empty():
				samples.append(sample)
		break
	_blend_support_by_model[key] = samples
	return samples


## A blended leg pose can extend farther than either keyed pose. The root
## clip track supplies the anchor each advance; lift only during that blend.
static func keep_blended_boots_above_ground(model: Node3D, skeleton: Skeleton3D, samples: Array[BootSample], ground_y: float) -> void:
	var skeleton_world := skeleton.global_transform
	var minimum_y := ground_y
	for sample in samples:
		var position := Vector3.ZERO
		for i in sample.bone_indices.size():
			position += (skeleton.get_bone_global_pose(sample.bone_indices[i]) * sample.bone_points[i]) * sample.weights[i]
		minimum_y = minf(minimum_y, (skeleton_world * position).y)
	if minimum_y < ground_y:
		model.position.y += (ground_y - minimum_y) / model.get_parent_node_3d().global_basis.y.y


## AnimationPlayer unter model_root; die Clips beziehen sich auf model_instance. manual: Einsatz treibt ihn selbst an.
static func attach_player(model_root: Node3D, model_instance: Node3D, library: AnimationLibrary, manual: bool) -> AnimationPlayer:
	var animation_player := AnimationPlayer.new()
	animation_player.name = "UnitVisualAnimationPlayer"
	if manual:
		animation_player.set("callback_mode_process", AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL)
	animation_player.add_animation_library("", library)
	model_root.add_child(animation_player)
	animation_player.root_node = animation_player.get_path_to(model_instance)
	model_root.set_meta("unit_animation_player_node", String(animation_player.name))
	return animation_player


## Zwischengespeicherte Bibliothek der Spielclips (nur die genannten Namen) aus dem Eintrag. Geteilt zwischen allen Figuren.
static func shared_library(entry: Dictionary, clip_names: PackedStringArray) -> AnimationLibrary:
	var clip_map: Dictionary = Dictionary(entry.get("animation_clip_map", {}))
	var key := "%s|%s" % [",".join(clip_names), JSON.stringify(clip_map)]
	if _libraries.has(key):
		return _libraries[key]
	var library := AnimationLibrary.new()
	for clip_name in clip_names:
		var ref: String = String(clip_map.get(clip_name, ""))
		if not MODELS.is_library_clip_ref(ref):
			continue
		var source: Animation = MODELS.load_library_clip(ref)
		if source == null:
			continue
		var clip: Animation = source.duplicate(true) as Animation
		finish_clip(clip, String(clip_name), entry)
		library.add_animation(clip_name, clip)
	_libraries[key] = library
	return library


# ------------------------------------------------------------------ Basis-Figur

## Die Figur der 3D-Basis: Katalog-Eintrag der Ruestungsstufe (derselbe Modellpfad wie im Einsatz), Modell auf den Boden,
## Team-Material, Player mit idle/walk/run (laeuft von selbst, spielt idle). null: Tripo-Figuren aus oder Modell fehlt
## -> der Aufrufer nimmt den alten Weg (avatar_visual der Kartendaten).
## Ergebnis: Node3D "BaseFigure" mit Meta figure_armor_id (gezeigte Stufe), figure_model_path, figure_height (Weltmasse),
## figure_idle_clip / figure_walk_clip und dem AnimationPlayer als Kind der Modellwurzel.
static func build_figure(armor_id: String, friendly: bool = true, units_per_meter: float = FIELD_SCALE.HOME_UNITS_PER_METER) -> Node3D:
	var entry: Dictionary = MODELS.figure_entry(armor_id, friendly)
	if entry.is_empty() or String(entry.get("model_family", "")) != MODELS.FAMILY:
		return null
	var path: String = String(entry.get("model_path", ""))
	var scene := ResourceLoader.load(path) as PackedScene
	if scene == null:
		return null
	var model_instance := scene.instantiate() as Node3D
	if model_instance == null:
		return null
	var figure := Node3D.new()
	figure.name = "BaseFigure"
	var model_scale: float = float(entry.get("scale", 0.5)) * (units_per_meter / FIELD_SCALE.LEGACY_UNITS_PER_METER)
	var model_root := make_model_root("FigureModel", model_scale, float(entry.get("rotation_degrees_y", 0.0)))
	figure.add_child(model_root)
	model_root.add_child(model_instance)
	floor_and_center(model_instance)
	MODELS.apply_team_material(model_instance, entry, friendly)
	var library := shared_library(entry, BASE_CLIPS)
	if library.has_animation("idle"):
		var player := attach_player(model_root, model_instance, library, false)
		player.play("idle")
	var bounds: Dictionary = local_visual_bounds(model_instance)
	var raw_height: float = (Vector3(bounds.get("max", Vector3.ZERO)).y - Vector3(bounds.get("min", Vector3.ZERO)).y) if bool(bounds.get("valid", false)) else 0.0
	figure.set_meta("figure_armor_id", String(entry.get("model_armor_id", "")))
	figure.set_meta("figure_requested_armor_id", armor_id)
	figure.set_meta("figure_model_path", path)
	figure.set_meta("figure_height", raw_height * model_scale)
	figure.set_meta("figure_idle_clip", "idle" if library.has_animation("idle") else "")
	figure.set_meta("figure_walk_clip", "walk" if library.has_animation("walk") else "")
	figure.set_meta("unit_team_material", String(model_instance.get_meta("unit_team_material", "")))
	return figure


## Der AnimationPlayer der Basis-Figur (null, wenn keiner).
static func figure_player(figure: Node3D) -> AnimationPlayer:
	if figure == null:
		return null
	var players: Array[Node] = figure.find_children("UnitVisualAnimationPlayer", "AnimationPlayer", true, false)
	return players[0] as AnimationPlayer if not players.is_empty() else null

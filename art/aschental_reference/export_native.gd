extends SceneTree
## Run under the author's lab project. The terrain stream comes from
## prepare_reference.py and the materials/light from the native lab scene.
const LAB_SCENE := "res://Stilbild/Station.tscn"
const TERRAIN_COORD := "world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;"
const PRODUCTION_COORD := "world_pos=VERTEX;"
const DETAIL_COORD := "world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;"
const DETAIL_LAB_COORD := "world_p=((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-reference_world_offset)/reference_world_scale;"
const DETAIL_CROP := Rect2(-120.0, -74.0, 260.0, 179.0)

var _textures: Dictionary = {}
var _materials: Dictionary = {}
var _detail_meshes: Dictionary = {}
var _failures := 0


func _initialize() -> void:
	call_deferred("_export")


func _export() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "--apron-only":
		_export_apron(args[1], args[2].path_join("apron.scn"))
		quit(1 if _failures > 0 else 0)
		return
	if args.size() != 2 or DisplayServer.get_name() == "headless":
		push_error("Run with a graphical Godot renderer and -- <cropped mesh binary> <output folder>.")
		quit(2)
		return
	var file := FileAccess.open(args[0], FileAccess.READ)
	if file == null:
		push_error("Unable to read the verified cropped archive mesh.")
		quit(2)
		return
	set_meta("test_standbild", true)
	var host := (load(LAB_SCENE) as PackedScene).instantiate()
	root.add_child(host)
	host.set_wheel(2)
	var site: Node3D = host.site
	var reference_surfaces: Array = site.get_meta("weitblick_bodenflaechen")
	if reference_surfaces.size() != 3:
		push_error("Expected exactly three original terrain surfaces.")
		host.free()
		quit(2)
		return
	var stage := Node3D.new()
	stage.name = "AschentalReferenceTerrain"
	root.add_child(stage)
	for original: MeshInstance3D in reference_surfaces:
		var piece := MeshInstance3D.new()
		piece.name = original.name
		piece.mesh = _read_mesh(file)
		piece.material_override = _portable_material(original.material_override, true)
		piece.cast_shadow = original.cast_shadow
		piece.lod_bias = original.lod_bias
		stage.add_child(piece)
		piece.owner = stage
		print("ASCHENTAL_REFERENCE_SURFACE ", piece.name, " ", piece.get_aabb(),
			" triangles=", piece.mesh.surface_get_array_index_len(0) / 3)
	if not file.eof_reached() and file.get_position() != file.get_length():
		_failures += 1
		push_error("Unexpected trailing geometry in the verified cropped archive stream.")
	_save_scene(stage, args[1].path_join("terrain.scn"))
	stage.free()
	var environment: Environment = site.environment.duplicate(true)
	var env_result := ResourceSaver.save(environment, args[1].path_join("environment.tres"))
	if env_result != OK:
		_failures += 1
		push_error("Unable to export archived lighting environment: %s" % error_string(env_result))
	_export_details(site, args[1].path_join("details.scn"))
	_export_apron(args[0].get_base_dir(), args[1].path_join("apron.scn"))
	host.free()
	print("ASCHENTAL_REFERENCE_EXPORT errors=", _failures, " embedded textures=", _textures.size())
	quit(1 if _failures > 0 else 0)


func _read_mesh(file: FileAccess) -> ArrayMesh:
	var vertices := file.get_32()
	var indices := file.get_32()
	if vertices == 0:
		if indices != 0:
			_failures += 1
			push_error("An empty archive surface has invalid indices.")
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(vertices * 12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(vertices * 12).to_vector3_array()
	arrays[Mesh.ARRAY_COLOR] = file.get_buffer(vertices * 16).to_color_array()
	arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(vertices * 8).to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(indices * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _save_scene(node: Node3D, path: String) -> void:
	var scene := PackedScene.new()
	var result := scene.pack(node)
	if result == OK:
		result = ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		_failures += 1
		push_error("Unable to export %s: %s" % [path, error_string(result)])


func _portable_texture(source: Texture2D) -> Texture2D:
	var id := source.get_instance_id()
	if _textures.has(id):
		return _textures[id]
	var image := source.get_image()
	if image == null or image.is_empty():
		_failures += 1
		push_error("Could not embed lab material texture " + source.resource_path)
		return null
	var portable := ImageTexture.create_from_image(image)
	portable.resource_name = source.resource_path.get_file().get_basename()
	_textures[id] = portable
	return portable


func _portable_material(source: Material, reference_coords: bool = false) -> Material:
	if source == null:
		return null
	var id := "%d:%d" % [source.get_instance_id(), int(reference_coords)]
	if _materials.has(id):
		return _materials[id]
	var portable: Material
	if source is ShaderMaterial:
		var copied := ShaderMaterial.new()
		var shader := Shader.new()
		var code: String = source.shader.code
		if reference_coords:
			if code.count(TERRAIN_COORD) != 1:
				_failures += 1
				push_error("Expected exactly one laboratory world-coordinate terrain sampler.")
			code = code.replace(TERRAIN_COORD, PRODUCTION_COORD)
		elif code.contains(DETAIL_COORD):
			# Batch transforms are already the archived placement. The host can
			# factor its uniform world placement out of the paint coordinates.
			code = code.replace("varying vec3 world_p;", "uniform vec3 reference_world_offset = vec3(0.0);
uniform float reference_world_scale = 1.0;
varying vec3 world_p;")
			code = code.replace(DETAIL_COORD, DETAIL_LAB_COORD)
		if code.contains("#include"):
			_failures += 1
			push_error("Unexpected external include in exported lab shader.")
		shader.code = code
		copied.shader = shader
		for parameter: Dictionary in source.shader.get_shader_uniform_list():
			var key := StringName(parameter.name)
			var value: Variant = source.get_shader_parameter(key)
			if value is Texture2D:
				value = _portable_texture(value)
			if value != null:
				copied.set_shader_parameter(key, value)
		portable = copied
	else:
		portable = source.duplicate()
		portable.resource_path = ""
		for property: Dictionary in source.get_property_list():
			if int(property.usage) & PROPERTY_USAGE_STORAGE == 0:
				continue
			var value: Variant = source.get(property.name)
			if value is Texture2D:
				portable.set(property.name, _portable_texture(value))
	portable.render_priority = source.render_priority
	_materials[id] = portable
	return portable


func _portable_mesh(source: Mesh) -> Mesh:
	var id := source.get_instance_id()
	if _detail_meshes.has(id):
		return _detail_meshes[id]
	var mesh: Mesh = source.duplicate()
	mesh.resource_path = ""
	if mesh is PrimitiveMesh:
		mesh.material = _portable_material(source.material)
	else:
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _portable_material(source.surface_get_material(i)))
	_detail_meshes[id] = mesh
	return mesh


func _export_details(site: Node3D, path: String) -> void:
	var ensemble := site.get_node_or_null("AussengelaendeDetails")
	if ensemble == null:
		_failures += 1
		push_error("Original sandstone and agave batches are missing.")
		return
	var stage := Node3D.new()
	stage.name = "AschentalReferenceDetails"
	root.add_child(stage)
	var copied := 0
	for original: MultiMeshInstance3D in ensemble.find_children("*", "MultiMeshInstance3D", true, false):
		var source := original.multimesh
		var placement := site.global_transform.affine_inverse() * original.global_transform
		var kept := PackedInt32Array()
		for i in source.instance_count:
			var p := placement * source.get_instance_transform(i).origin
			if DETAIL_CROP.has_point(Vector2(p.x, p.z)):
				kept.append(i)
		if kept.is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = source.transform_format
		batch.use_colors = source.use_colors
		batch.use_custom_data = source.use_custom_data
		batch.mesh = _portable_mesh(source.mesh)
		batch.instance_count = kept.size()
		for i in kept.size():
			var source_index := kept[i]
			batch.set_instance_transform(i, source.get_instance_transform(source_index))
			if batch.use_colors:
				batch.set_instance_color(i, source.get_instance_color(source_index))
			if batch.use_custom_data:
				batch.set_instance_custom_data(i, source.get_instance_custom_data(source_index))
		var group := MultiMeshInstance3D.new()
		group.name = original.name
		group.transform = placement
		group.multimesh = batch
		group.cast_shadow = original.cast_shadow
		group.material_override = _portable_material(original.material_override)
		stage.add_child(group)
		group.owner = stage
		copied += kept.size()
	print("ASCHENTAL_REFERENCE_DETAILS ", stage.get_child_count(), " batches and ", copied, " instances")
	_save_scene(stage, path)
	stage.free()


func _export_apron(scratch: String, path: String) -> void:
	var stage := Node3D.new()
	stage.name = "AschentalReferenceApron"
	root.add_child(stage)
	var names := ["Hang", "Klippen", "DurchgehenderTalboden"]
	var triangles := 0
	for edge: String in ["north", "south"]:
		var file := FileAccess.open(scratch.path_join("aschental_apron_%s.bin" % edge), FileAccess.READ)
		if file == null:
			_failures += 1
			push_error("Unable to read the verified %s scenery strip." % edge)
			continue
		for i in names.size():
			var mesh := _read_mesh(file)
			if mesh == null:
				continue
			var piece := MeshInstance3D.new()
			piece.name = "%s_%s" % [edge, names[i]]
			piece.mesh = mesh
			piece.lod_bias = 8.0
			piece.set_meta("reference_material_slot", i)
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stage.add_child(piece)
			piece.owner = stage
			triangles += mesh.surface_get_array_index_len(0) / 3
		if file.get_position() != file.get_length():
			_failures += 1
			push_error("Unexpected trailing geometry in the verified %s strip." % edge)
	if _failures == 0:
		_save_scene(stage, path)
	print("ASCHENTAL_REFERENCE_APRON ", stage.get_child_count(), " surfaces and ", triangles, " triangles")
	stage.free()

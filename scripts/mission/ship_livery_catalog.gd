extends RefCounted
## Weltraum P2: Lackierung aus der Fraktion. Reine Darstellung; die Fraktion bleibt Metadatum des Raumkampf-Owners.
## Piraten (faction_id "pirates") bekommen auf Sturmvogel und Pallasch einen Material-Override, kein zweites Modell.
const SHADER_PATH := "res://shaders/pirate_livery.gdshader"
const PIRATE_FACTION := "pirates"
const PIRATE_LIVERY := "pirate"
const LIVERY_MODELS := ["cutlass", "buccaneer"]
## Gemeinsame Markenfarbe fuer Piratenschiffe auf Orbitkarte und Sternkarte (Rostrot, Graphit als Fuellung).
const PIRATE_MARKER := Color(0.78, 0.27, 0.14)
const PIRATE_MARKER_FILL := Color(0.16, 0.16, 0.17)
const META_KEY := "ship_livery"

static var _shader: Shader
## Gemeinsame Lackmaterialien je Quellmaterial und Achslage. Sie leben laenger als die Schiffsknoten: gleiche Schiffe teilen
## sich ein Material, und das Material wird nie vor der Render-Instanz frei (sonst meldet der Dummy-Renderer Fehler).
const MATERIAL_CACHE_LIMIT := 128
static var _materials := {}

static func livery_for(faction_id: String, model_id: String) -> String:
	return PIRATE_LIVERY if faction_id == PIRATE_FACTION and LIVERY_MODELS.has(model_id) else ""

static func marker_color(faction_id: String, fallback: Color) -> Color:
	return PIRATE_MARKER if faction_id == PIRATE_FACTION else fallback

## Legt die Lackierung auf alle MeshInstance3D unter root (Flaechen-Override, Original-Material bleibt im Mesh).
## bounds_min/bounds_size: Modellmasse aus frontier_ship_visual_catalog (Nase auf +Z). Gibt die Zahl der belegten Flaechen zurueck.
static func apply(root: Node3D, livery: String, bounds_min: Variant = null, bounds_size: Variant = null) -> int:
	if root == null or livery != PIRATE_LIVERY: return 0
	if _shader == null: _shader = load(SHADER_PATH) as Shader
	if _shader == null: return 0
	var z_min := -8.0
	var z_len := 16.0
	if bounds_min is Array and bounds_size is Array and bounds_min.size() == 3 and bounds_size.size() == 3:
		z_min = float(bounds_min[2]); z_len = maxf(0.001, float(bounds_size[2]))
	var surfaces := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children(): stack.append(child)
		var mesh_node := node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null: continue
		# Modellachsen (Nase +Z, Seite +X) in die lokalen Koordinaten dieses Meshes umrechnen.
		var to_root := _relative_transform(root, mesh_node)
		var inverse := to_root.affine_inverse()
		var nose_local := (inverse.basis * Vector3(0, 0, 1)).normalized()
		var side_local := (inverse.basis * Vector3(1, 0, 0)).normalized()
		var origin_shift := Vector3(0, 0, 1).dot(to_root.origin)
		var scale_along := (to_root.basis * nose_local).length()
		for index in mesh_node.mesh.get_surface_count():
			var source := mesh_node.get_active_material(index)
			var min_z := (z_min - origin_shift) / maxf(scale_along, 0.0001)
			var length_z := z_len / maxf(scale_along, 0.0001)
			var key := "%d|%s|%s|%.4f|%.4f" % [source.get_instance_id() if source != null else 0, nose_local, side_local, min_z, length_z]
			var material: ShaderMaterial = _materials.get(key)
			if material == null:
				material = _make_material(source, nose_local, side_local, min_z, length_z)
				if _materials.size() < MATERIAL_CACHE_LIMIT: _materials[key] = material
			mesh_node.set_surface_override_material(index, material)
			surfaces += 1
	root.set_meta(META_KEY, livery)
	return surfaces

static func _make_material(source: Material, nose_local: Vector3, side_local: Vector3, min_z: float, length_z: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _shader
	if source is BaseMaterial3D:
		material.set_shader_parameter("base_color", source.albedo_color)
		if source.albedo_texture != null:
			material.set_shader_parameter("albedo_tex", source.albedo_texture)
			material.set_shader_parameter("has_albedo_tex", true)
		if source.normal_enabled and source.normal_texture != null:
			material.set_shader_parameter("normal_tex", source.normal_texture)
			material.set_shader_parameter("has_normal_tex", true)
	material.set_shader_parameter("nose_axis", nose_local)
	material.set_shader_parameter("side_axis", side_local)
	# Masse im Modellraum -> Mesh-Raum (Verschiebung und Massstab entlang der Nase).
	material.set_shader_parameter("model_min_z", min_z)
	material.set_shader_parameter("model_length_z", length_z)
	return material

static func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D: result = (current as Node3D).transform * result
		current = current.get_parent()
	return result

extends RefCounted
## The roof meshes from the Frontier lab share the source models' local pivots.
## Assign them to the live cutaway nodes so visibility and door ownership stay there.
const HOME_MODEL := "res://art/tripo_models_20261124/basis_home_pod_4k_01_geschlossen.glb"
const HALL_MODEL := "res://art/tripo_models_20261124/basis_lager_werkstatt_01_geschlossen.glb"
const ASSET_DIR := "res://art/frontier_reference_roofs/"
const HOME := "Dach.glb"
const STATION_HOME := "Aschental-Homepod.res"
const CORRIDOR := "Gangschale.glb"
const JUNCTION := "Kreuzungsschale.glb"
const HALL := "Werkstattschale.glb"
const HALL_WITH_PORT := "Dach-mit-Torsturz.glb"


static func fit_building(model: Node3D, model_path: String) -> bool:
	var asset: String
	match model_path:
		HOME_MODEL:
			asset = HOME
		HALL_MODEL:
			asset = HALL
		_:
			return false
	var roof := model.find_child("Dach", true, false) as MeshInstance3D
	return _fit_roof(roof, asset, source_mesh(asset))


static func fit_station(station: Node3D) -> void:
	var home := station.find_child("Homepoddach", true, false) as MeshInstance3D
	var has_previous_cap := home != null and home.has_node("Runddach")
	var paint := source_mesh(HOME)
	if paint != null and _fit_roof(home, STATION_HOME, source_mesh(STATION_HOME)):
		home.set_surface_override_material(0, paint.surface_get_material(0))
		if has_previous_cap:
			# Undo the old cap's offset for the fittings now that the source roof is back.
			var offset := home.global_basis.inverse() * station.global_basis * Vector3(-0.15, 0.63, 0.64)
			for part: String in ["tripo_part_5", "tripo_part_68", "tripo_part_69"]:
				var fitting := home.get_node_or_null(part) as Node3D
				if fitting != null:
					fitting.position -= offset
	_fit_roof(station.find_child("Gangdach", true, false) as MeshInstance3D, CORRIDOR, source_mesh(CORRIDOR))
	_fit_roof(station.find_child("Kreuzungsdach", true, false) as MeshInstance3D, JUNCTION, source_mesh(JUNCTION))
	var hall := station.find_child("Werkstattdach", true, false) as MeshInstance3D
	var finish := source_mesh(HALL)
	if finish != null and _fit_roof(hall, HALL_WITH_PORT, source_mesh(HALL_WITH_PORT)):
		# The open-front lab variant uses the closed shell's authored paint atlas.
		hall.set_surface_override_material(0, finish.surface_get_material(0))


static func source_mesh(asset: String) -> Mesh:
	var path := ASSET_DIR + asset
	if asset == STATION_HOME:
		return load(path) as ArrayMesh
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := load(path) as PackedScene
	var state := scene.get_state()
	for node in state.get_node_count():
		for property in state.get_node_property_count(node):
			if state.get_node_property_name(node, property) == &"mesh":
				return state.get_node_property_value(node, property) as Mesh
	return null


static func _fit_roof(roof: MeshInstance3D, asset: String, mesh: Mesh) -> bool:
	if roof == null or mesh == null:
		return false
	var cap := roof.get_node_or_null("Runddach")
	if cap != null:
		cap.free()
	for surface in roof.get_surface_override_material_count():
		roof.set_surface_override_material(surface, null)
	roof.material_override = null
	roof.mesh = mesh
	roof.set_meta(&"reference_roof", asset)
	return true

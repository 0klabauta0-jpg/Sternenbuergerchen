extends SceneTree

const CHECKPOINT := preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const BLOCKING := preload("res://scripts/terrain/outpost_structure_blocking.gd")
const REGISTRY := preload("res://scripts/terrain/terrain_registry.gd")
const DRESSING := preload("res://scripts/terrain/place_reference_dressing.gd")
const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const TILE := preload("res://scripts/terrain/terrain_tile_data.gd")
const GM01 := preload("res://scripts/terrain/frontier_gm01_layout.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
	print("PASS: " if condition else "FAIL: ", label)


func _run() -> void:
	for path in CHECKPOINT.REFERENCES:
		_verify_region(path)
		await process_frame
	_verify_module()
	_verify_gm01()
	print("FIELD_SCALE_REGIONS failures=", failures)
	quit(0 if failures == 0 else 1)


func _verify_region(path: String) -> void:
	var current := TerrainMapData.load_from_file(path)
	var present: Dictionary = current.get_place_presentation()
	_check(current.get_grid_topology() == "hex_axial_v1" and int(present.get("field_asset_scale_revision", 0)) == 1, path + " loads the new layout on the fixed Hex grid")
	var container_scale_ok := true
	var count := 0
	var compact_cargo := path.get_file() == "satellite_crash_site.json" and bool(present.get("field_fixtures", false))
	var expected_cargo_scale := SCALE.UNITS_PER_METER * (2.5 / 6.0 if compact_cargo else 1.0)
	for prop: Dictionary in present.get("props", []):
		if not String(prop.path).ends_with("/frachtcontainer_01.glb"):
			continue
		count += 1
		container_scale_ok = container_scale_ok and is_equal_approx(float(prop.scale), expected_cargo_scale)
	_check(count > 0 and container_scale_ok, path + " cargo uses the authored regional dimensions")
	if CHECKPOINT.PLANET_CLIFFS_REFERENCES.has(path):
		_verify_plateau_routes(path, current, present)
	var reference := CHECKPOINT.reference_for(path)
	var previous := CHECKPOINT.load_previous(path, reference)
	_check(previous != null, path + " previous map reconstructs")
	if previous == null:
		return
	_check(previous.get_marker_ids() == current.get_marker_ids() and previous.get_patrol_paths() == current.get_patrol_paths(), path + " checkpoints keep marker identities and patrol paths")
	var terrain := _make_registry(previous)
	_check(terrain.get_checkpoint_map_fingerprint() == reference.fingerprint, path + " pre-migration checkpoint terrain fingerprint matches exactly")
	terrain.free()


func _verify_plateau_routes(path: String, current: TerrainMapData, presentation: Dictionary) -> void:
	var routes: Array = presentation.get("regional_plateau_routes", [])
	var terrain := _make_registry(current)
	_check(not routes.is_empty(), path + " has paths prepared on the cliff slope")
	for route: Array in routes:
		for lane: Array in route:
			for index: int in range(1, lane.size()):
				var lower := Vector2i(int(lane[index - 1][0]), int(lane[index - 1][1]))
				var upper := Vector2i(int(lane[index][0]), int(lane[index][1]))
				_check(upper in terrain.get_legal_hex_neighbors(lower) and lower in terrain.get_legal_hex_neighbors(upper),
					"%s ramp %s to %s is passable in both directions" % [path, lower, upper])
	var center := Vector2.ZERO
	var plateaus := 0
	for prop: Dictionary in presentation.get("props", []):
		if prop.get("asset") != "regional_plateau_01":
			continue
		plateaus += 1
		center = Vector2(float(prop.center[0]), float(prop.center[1]))
		_check(is_equal_approx(float(prop.scale), 0.96 * SCALE.UNITS_PER_METER) and not prop.has("vertical_scale"),
			path + " plateau uses three times the base width, depth and height")
		var center_cell := HexGrid.round_axial(HexGrid.plane_to_axial(center))
		_check(not terrain.is_walkable(center_cell) and terrain.blocks_los_at_grid(center_cell), path + " plateau has a physical blocker")
	_check(plateaus > 0, path + " has an authored plateau rock")
	terrain.free()
	var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHECKPOINT.PLANET_CLIFFS_REFERENCES[path]))
	var receipt := CHECKPOINT.reference_for_checkpoint(path, reference.map_id, reference.fingerprint)
	var previous := CHECKPOINT.load_previous(path, receipt)
	_check(previous != null and not previous.get_place_presentation().has("regional_plateau_routes"),
		path + " previous visuals and cliff paths are restored")
	if previous != null:
		var historical := _make_registry(previous)
		_check(historical.get_checkpoint_map_fingerprint() == reference.fingerprint,
			path + " pre-plateau checkpoint terrain fingerprint matches exactly")
		historical.free()


func _make_registry(map: TerrainMapData) -> TerrainRegistry:
	map.activate_hex_tactical_runtime()
	var terrain := REGISTRY.new()
	var iso := map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), iso.half_width, iso.half_height, map.get_grid_topology())
	for tile in map.get_tiles():
		terrain.register_tile(tile)
	BLOCKING.apply_to_registry(map, terrain)
	return terrain


func _verify_module() -> void:
	var view := VIEW.new()
	var models := Node3D.new()
	view.add_child(models)
	view.set("_map_root", models)
	view.set("_active_grid_topology", "hex_axial_v1")
	var id := "station_set_wall_door_center"
	var tile := TILE.new({"tile_id": "frame", "type_id": id, "grid_position": Vector2i.ZERO})
	var added: bool = view.call("_add_asset_model_visual", tile, 0.0, id, true)
	_check(added, "Native modular lintel scene renders")
	if added:
		var frame := models.get_child(0) as Node3D
		var stage := Node3D.new()
		root.add_child(stage)
		models.remove_child(frame)
		stage.add_child(frame)
		var bounds := DRESSING.mesh_bounds(frame, stage)
		_check(absf(bounds.position.y / SCALE.UNITS_PER_METER - 2.10) <= 0.02, "Imported station lintel at 2.10m above the threshold, measured %.3fm" % (bounds.position.y / SCALE.UNITS_PER_METER))
		stage.free()
	view.free()

func _verify_gm01() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var layout := GM01.build(stage)
	var shells: Array[Node] = layout.root.find_children("ClosedExterior_*", "Node3D", true, false)
	_check(shells.size() >= 3, "The real GM01 generator builds the closed structures")
	for shell in shells:
		var door := shell.get_node("ClosedDoor") as MeshInstance3D
		var bounds := DRESSING.mesh_bounds(door, stage)
		_check(absf(bounds.size.y / SCALE.UNITS_PER_METER - 2.10) <= 0.02, String(shell.name) + " door panel height follows the field metre")
	stage.free()

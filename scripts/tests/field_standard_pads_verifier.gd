extends SceneTree
## The actual prepared maps, renderer, hull raster, landing contract and saves.
const BLOCK := preload("res://scripts/terrain/outpost_structure_blocking.gd")
const REGISTRY := preload("res://scripts/terrain/terrain_registry.gd")
const HISTORY := preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const HEX := preload("res://scripts/terrain/hex_grid.gd")
const LANDING := preload("res://scripts/mission/field_landing_contract.gd")
const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PROFILE := preload("res://scripts/mission/polisa_ground_body_profile.gd")
const BODY := preload("res://scripts/mission/hex_ground_ship_footprint.gd")
const GM01 := preload("res://scripts/terrain/frontier_gm01_layout.gd")
const SCALE := preload("res://scripts/terrain/field_asset_scale.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print("PASS: " if value else "FAIL: ", label)


func _run() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		paths = PackedStringArray(HISTORY.STANDARD_PAD_REFERENCES.keys())
	for path in paths:
		_verify_map(path)
		await process_frame
	print("FIELD_STANDARD_PADS checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)


func _registry(map: TerrainMapData) -> Node:
	map.activate_hex_tactical_runtime()
	var registry := REGISTRY.new()
	var iso := map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), iso.half_width, iso.half_height, map.get_grid_topology())
	for tile in map.get_tiles():
		registry.register_tile(tile)
	BLOCK.apply_to_registry(map, registry)
	return registry


func _verify_map(path: String) -> void:
	var map := TerrainMapData.load_from_file(path)
	var registry := _registry(map)
	var view := VIEW.new()
	root.add_child(view)
	view.configure_from_map(map)
	var decks := LANDING.authored_decks(map)
	_check(not decks.is_empty(), path + " has authored deck metadata")
	var covered: Dictionary = {}
	for pad: Dictionary in decks:
		_check(pad.get("field_craft_scale", false), String(pad.id) + " is at field scale")
		var point := Vector2(float(pad.center[0]), float(pad.center[1]))
		var grid := HEX.round_axial(HEX.plane_to_axial(point))
		var position: Vector2 = registry.grid_to_world(grid)
		var deck := Rect2(point - Vector2(6.5, 8.0), Vector2(13.0, 16.0))
		var deck_cells := BLOCK.cells_in_rect(deck)
		var overlap := false
		for cell in deck_cells:
			overlap = overlap or covered.has(cell)
			covered[cell] = true
		_check(not overlap and LANDING.validate_cells(registry, deck_cells).ok, String(pad.id) + " deck is level, clear and separate")
		var click: Vector2 = registry.grid_to_world(grid + Vector2i(3, -2))
		var center: Variant = LANDING.authored_deck_center(map, registry, click)
		var landing := LANDING.resolve(registry, position, "deck-test", 0.1, 0.1, [], 0.0)
		_check(center == position and landing.ok and landing.resolved_lz_position == position,
			String(pad.id) + " an off-center selection reaches the same deck hex without scatter")
		for model in ["cutlass", "buccaneer"]:
			_check(_hull_fits(view, registry, position, model), String(pad.id) + " clear measured " + model + " hull")
	if map.get_authored_visual_layout_id() == GM01.LAYOUT_ID:
		_verify_gm01_cargo(view, registry)
	view.free()
	if HISTORY.STANDARD_PAD_REFERENCES.has(path):
		var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HISTORY.STANDARD_PAD_REFERENCES[path]))
		var receipt := HISTORY.reference_for_checkpoint(path, expected.map_id, expected.fingerprint)
		var previous := HISTORY.load_previous(path, receipt)
		_check(previous != null, path + " restores the previous layout")
		if previous != null:
			var old := _registry(previous)
			_check(old.get_checkpoint_map_fingerprint() == expected.fingerprint, path + " prior Registry fingerprint is exact")
			old.free()
	registry.free()


func _verify_gm01_cargo(view: Node, registry: Node) -> void:
	var layout: Node3D = view.get("_authored_visual_layout_root")
	for index in range(3):
		var container := layout.get_node_or_null("SupplyContainer_%02d" % index) as Node3D
		_check(container != null and container.scene_file_path == GM01.FIELD_CARGO,
			"GM01 supply container %d uses the measured source" % index)
		if container == null:
			continue
		var grid := HEX.round_axial(HEX.plane_to_axial(Vector2(container.position.x, container.position.z)))
		var tile = registry.get_tile_at_grid(grid)
		_check(container.scale.is_equal_approx(Vector3.ONE * SCALE.UNITS_PER_METER)
			and tile != null and not registry.is_walkable(grid) and tile.cover_value == 40,
			"GM01 cargo %d uses play scale and owns usable physical cover" % index)


func _hull_fits(view: Node, registry: Node, position: Vector2, model: String) -> bool:
	var craft := {"craft_id": "standard-deck-verifier", "model_id": model}
	var payload := {"craft_id": craft.craft_id, "model_id": model, "state": "landed",
		"flight_heading_origin": position + Vector2(1024, 1024), "dropship_target_position": position}
	var projection: Dictionary = view.get_landed_craft_body_projection(craft, payload, position)
	var checked := PROFILE.from_projection(craft, projection)
	var footprint := BODY.new().cells_for_body(registry, craft, position, checked.get("profile", {}))
	return (checked.ok and is_equal_approx(float(projection.get("model_scale", 0.0)), 0.88)
		and footprint.ok and LANDING.validate_cells(registry, footprint.blocked_cells).ok)

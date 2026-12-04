extends SceneTree
## The actual prepared maps, renderer, hull raster, landing contract and saves.
const ROOFS := preload("res://scripts/terrain/frontier_reference_roofs.gd")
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
	if not decks.is_empty():
		_verify_free_hulls(map, view, registry, decks[0])
	if map.get_authored_visual_layout_id() == GM01.LAYOUT_ID:
		if map.get_place_presentation().get(GM01.FIELD_FIXTURES_KEY, false):
			_verify_gm01_current_fixtures(view, registry)
			_verify_gm01_previous_plateaus()
			_verify_gm01_previous_props()
		else:
			_verify_gm01_cargo(view, registry)
			_verify_gm01_installations(view, registry)
		_verify_gm01_previous_installations()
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


func _verify_gm01_current_fixtures(view: Node, registry: Node) -> void:
	var layout: Node3D = view.get("_authored_visual_layout_root")
	var generator := layout.get_node_or_null("FieldServiceGenerator") as Node3D
	if generator == null:
		_check(false, "GM01 service generator is installed")
		return
	var generator_bounds := GM01._combined_bounds(generator, layout)
	var generator_grid := HEX.round_axial(HEX.plane_to_axial(Vector2(generator.position.x, generator.position.z)))
	var generator_tile = registry.get_tile_at_grid(generator_grid)
	_check(generator.scene_file_path == GM01.FIELD_GENERATOR
		and generator_bounds.size.is_equal_approx(Vector3(2.5, 1.6, 1.5) * SCALE.UNITS_PER_METER)
		and generator_tile != null and not registry.is_walkable(generator_grid)
		and registry.blocks_los_at_grid(generator_grid) and generator_tile.cover_value == 50,
		"GM01 metre-authored generator has matching ground occupation and cover")
	for node in ["SupplyContainer_00", "SupplyContainer_01", "SupplyContainer_02",
			"YardContainer_00", "YardContainer_01", "YardContainer_02", "DeliveryContainer_00"]:
		var cargo := layout.get_node_or_null(node) as Node3D
		if cargo == null:
			_check(false, node + " is installed")
			continue
		var bounds := GM01._combined_bounds(cargo, layout)
		var grid := HEX.round_axial(HEX.plane_to_axial(Vector2(cargo.position.x, cargo.position.z)))
		var tile = registry.get_tile_at_grid(grid)
		var size_multiplier := 2.0 if node == "YardContainer_00" else 1.0
		var compact_bounds := bounds.size / size_multiplier
		_check(cargo.scene_file_path == GM01.FIELD_CARGO
			and compact_bounds.x <= generator_bounds.size.x + 0.001
			and compact_bounds.y <= generator_bounds.size.y + 0.001
			and compact_bounds.z <= generator_bounds.size.z + 0.001
			and (size_multiplier == 1.0 or bounds.size.x > generator_bounds.size.x)
			and tile != null and not registry.is_walkable(grid) and tile.cover_value == 40
			and tile.surface_type != "road",
			"GM01 %s has its %sx cargo bounds and clear roadside placement" % [node, size_multiplier])
	_check(layout.get_node_or_null("YardContainer_00_Upper") == null, "GM01 no double-height cargo remains")
	for item in [["FieldHomePod", GM01.FIELD_HOME], ["FieldWarehouse", GM01.FIELD_WAREHOUSE],
			["FieldWarehouseEast", GM01.FIELD_WAREHOUSE]]:
		var structure := layout.get_node_or_null(item[0]) as Node3D
		var roof := structure.find_child("Dach", true, false) as MeshInstance3D if structure != null else null
		var asset := ROOFS.HOME if item[1] == GM01.FIELD_HOME else ROOFS.HALL
		_check(structure != null and structure.scene_file_path == item[1]
			and roof != null and roof.mesh == ROOFS.source_mesh(asset),
			"GM01 " + item[0] + " uses its updated building and authored roof")
	var worklife := layout.get_node_or_null("FrontierUseGroups") as Node3D
	_check(worklife != null
		and not worklife.has_node("Working_table-display")
		and not worklife.has_node("Working_computer")
		and not worklife.has_node("TerminalPedestal")
		and not worklife.has_node("ArrivalBench")
		and not worklife.has_node("DeliveredParcel"),
		"GM01 central display, terminal, bench and parcels are absent")
	if worklife != null:
		_check(Array(worklife.get("footprints")).is_empty(), "Hidden GM01 furnishings provide no authored blockers")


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


func _verify_free_hulls(map: TerrainMapData, view: Node, registry: Node, pad: Dictionary) -> void:
	var center := Vector2(float(pad.center[0]), float(pad.center[1]))
	var grid := HEX.round_axial(HEX.plane_to_axial(center + Vector2(0, 9.5)))
	var world: Vector2 = registry.grid_to_world(grid)
	_check(LANDING.uses_field_body_scale(map) and LANDING.authored_deck_center(map, registry, world) == null,
		map.get_map_name() + " has the same calibration off its deck")
	for model in ["cutlass", "buccaneer"]:
		var craft := {"craft_id": "free-field-verifier", "model_id": model}
		var payload := {"craft_id": craft.craft_id, "model_id": model, "state": "landed",
			"flight_heading_origin": world + Vector2(1024, 1024), "dropship_target_position": world}
		var projection: Dictionary = view.get_landed_craft_body_projection(craft, payload, world)
		payload.flight_heading_origin = world + Vector2(-1024, 1024)
		var turned: Dictionary = view.get_landed_craft_body_projection(craft, payload, world)
		_check(projection.get("ok", false) and turned.get("ok", false)
			and is_equal_approx(float(projection.get("model_scale", 0.0)), 0.88)
			and not is_equal_approx(float(projection.get("yaw_degrees", 0.0)), float(turned.get("yaw_degrees", 0.0))),
			map.get_map_name() + " " + model + " uses its full size and retains its incoming heading")
		var bound := PROFILE.from_projection(craft, projection)
		if not bound.get("ok", false):
			continue
		var old_profile: Dictionary = bound.profile.duplicate()
		old_profile.model_scale /= 4.0
		payload.ground_body_profile = old_profile
		var restored: Dictionary = view.get_landed_craft_body_projection(craft, payload, world)
		_check(restored.get("ok", false) and is_equal_approx(float(restored.get("model_scale", 0.0)), 0.22)
			and is_equal_approx(float(restored.get("yaw_degrees", 0.0)), old_profile.yaw_degrees),
			map.get_map_name() + " " + model + " respects a previously bound small hull and yaw")


func _verify_gm01_installations(view: Node, registry: Node) -> void:
	var layout: Node3D = view.get("_authored_visual_layout_root")
	var checks_by_node := [
		["YardContainer_00", GM01.FIELD_CARGO, Vector3(6, 2.6, 2.5), 40, true],
		["YardContainer_01", GM01.FIELD_CARGO, Vector3(6, 2.6, 2.5), 40, true],
		["YardContainer_02", GM01.FIELD_CARGO, Vector3(6, 2.6, 2.5), 40, true],
		["FieldCommunicationsMast", GM01.FIELD_MAST, Vector3(2.8383, 10.0, 2.936), 10, false],
	]
	for item in checks_by_node:
		var visual := layout.get_node_or_null(item[0]) as Node3D
		_check(visual != null and visual.scene_file_path == item[1]
			and visual.scale.is_equal_approx(Vector3.ONE * SCALE.UNITS_PER_METER),
			"GM01 " + item[0] + " installs the full-scale measured source")
		if visual == null:
			continue
		var bounds := GM01._combined_bounds(visual, layout)
		var grid := HEX.round_axial(HEX.plane_to_axial(Vector2(visual.position.x, visual.position.z)))
		var tile = registry.get_tile_at_grid(grid)
		_check(is_equal_approx(bounds.position.y, 0.0) and is_equal_approx(bounds.size.y, item[2].y * SCALE.UNITS_PER_METER)
			and tile != null and not registry.is_walkable(grid) and registry.blocks_los_at_grid(grid) == item[4]
			and int(tile.cover_value) == int(item[3]),
			"GM01 " + item[0] + " fits the authored floor, navigation, cover and sightline")
	var base := layout.get_node_or_null("YardContainer_00") as Node3D
	var upper := layout.get_node_or_null("YardContainer_00_Upper") as Node3D
	_check(base != null and upper != null and is_equal_approx(upper.position.y - base.position.y, 2.6 * SCALE.UNITS_PER_METER),
		"GM01 stacked container sits flush on the lower container")


func _verify_gm01_previous_plateaus() -> void:
	const PREVIOUS := "4f04cbe48c2b11ae887430dfd74465d40483f11d116a271ffb249c2c571edd3d"
	var receipt := HISTORY.reference_for_checkpoint(HISTORY.GM01_MAP, "GM01 Frontier Hex 96x98", PREVIOUS)
	var previous := HISTORY.load_previous(HISTORY.GM01_MAP, receipt)
	_check(previous != null and not previous.get_place_presentation().has(GM01.PLATEAU_LAYOUT_KEY)
		and previous.get_place_presentation().get(GM01.FIELD_PROPS_REVISED_KEY, false),
		"GM01 pre-plateau checkpoint restores the previous rock layout and keeps its revised props")
	if previous != null:
		var registry := _registry(previous)
		_check(registry.get_checkpoint_map_fingerprint() == PREVIOUS,
			"GM01 pre-plateau Registry fingerprint is exact")
		registry.free()


func _verify_gm01_previous_props() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HISTORY.GM01_PROPS_PREVIOUS))
	var receipt := HISTORY.reference_for_checkpoint(HISTORY.GM01_MAP, expected.map_id, expected.fingerprint)
	var previous := HISTORY.load_previous(HISTORY.GM01_MAP, receipt)
	_check(previous != null and not previous.get_place_presentation().get(GM01.FIELD_PROPS_REVISED_KEY, false),
		"GM01 previous furnishings and cargo visual revision is restored")
	if previous != null:
		var registry := _registry(previous)
		_check(registry.get_checkpoint_map_fingerprint() == expected.fingerprint,
			"GM01 previous furnishings and cargo Registry fingerprint is exact")
		registry.free()


func _verify_gm01_previous_installations() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HISTORY.GM01_INSTALLATIONS_PREVIOUS))
	var receipt := HISTORY.reference_for_checkpoint(HISTORY.GM01_MAP, expected.map_id, expected.fingerprint)
	var previous := HISTORY.load_previous(HISTORY.GM01_MAP, receipt)
	_check(previous != null and not previous.get_place_presentation().get(GM01.FIELD_INSTALLATIONS_KEY, false),
		"GM01 earlier field-deck save selects its matching visual layout")
	if previous != null:
		var registry := _registry(previous)
		_check(registry.get_checkpoint_map_fingerprint() == expected.fingerprint,
			"GM01 earlier field-deck save restores exact gameplay cells")
		registry.free()

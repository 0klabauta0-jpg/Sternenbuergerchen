extends SceneTree
## Verifies the real authored outposts against the terrain and legacy revisions.
const MODEL := preload("res://scripts/terrain/outpost_structure_models.gd")
const BLOCK := preload("res://scripts/terrain/outpost_structure_blocking.gd")
const REGISTRY := preload("res://scripts/terrain/terrain_registry.gd")
const HISTORY := preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const HEX := preload("res://scripts/terrain/hex_grid.gd")
const LANDING := preload("res://scripts/mission/field_landing_contract.gd")
const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const PROFILE := preload("res://scripts/mission/polisa_ground_body_profile.gd")
const BODY := preload("res://scripts/mission/hex_ground_ship_footprint.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if not value:
		failures += 1
	print("PASS: " if value else "FAIL: ", label)


func _run() -> void:
	for path: String in HISTORY.OUTPOST_REFERENCES:
		_verify_map(path)
		await process_frame
	print("FIELD_OUTPOST_SITES failures=", failures)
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


func _flood(registry: Node, start: Vector2i) -> Dictionary:
	var reached := {start: true}
	var open: Array[Vector2i] = [start]
	var head := 0
	while head < open.size():
		var at := open[head]
		head += 1
		for neighbor: Vector2i in registry.get_legal_hex_neighbors(at):
			if not reached.has(neighbor):
				reached[neighbor] = true
				open.append(neighbor)
	return reached


func _verify_map(path: String) -> void:
	var map := TerrainMapData.load_from_file(path)
	var registry := _registry(map)
	var view := VIEW.new()
	root.add_child(view)
	view.configure_from_map(map)
	var site_entries := MODEL.entries_for_map(map)
	var hulls := BLOCK.hulls(map)
	_check(not site_entries.is_empty() and hulls.size() == site_entries.size() * 2, path + " each building and lift owns a hull")
	for hull: Dictionary in hulls:
		var cells := BLOCK.cells_in_rect(hull.rect)
		var coherent := not cells.is_empty()
		for grid in cells:
			coherent = coherent and registry.get_tile_at_grid(grid) != null and not registry.is_walkable(grid) and registry.blocks_los_at_grid(grid)
		_check(coherent, String(hull.id) + " actual registry blocks the new physical hull")
	for entry in site_entries:
		var id: String = entry.id
		var expected := 13.6 if id == "relay_ridge" else SCALE.UNITS_PER_METER
		_check(is_equal_approx(float(entry.scale), expected), id + " physically calibrated building scale")
		var marker: Vector2i = registry.world_to_grid(map.get_marker_position(entry.marker_id))
		var reached := _flood(registry, marker)
		var extras: Array = entry.get("extras", [])
		var pad: Dictionary = extras[1]
		var anchor := BLOCK.marker_plane(map, entry.marker_id)
		var midpoint := anchor + Vector2(pad.offset[0], pad.offset[1])
		var center := HEX.round_axial(HEX.plane_to_axial(midpoint))
		var rect := Rect2(midpoint - Vector2(pad.size[0], pad.size[1]) * 0.5, Vector2(pad.size[0], pad.size[1]))
		var landing := LANDING.validate_cells(registry, BLOCK.cells_in_rect(rect))
		_check(reached.has(center) and landing.get("ok", false), id + " new landable deck links to the merchant on the real terrain")
		_verify_pad_ship(view, registry, center, id)
	view.free()
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(HISTORY.OUTPOST_REFERENCES[path]))
	var reference := HISTORY.reference_for_checkpoint(path, source.map_id, source.fingerprint)
	var previous := HISTORY.load_previous(path, reference)
	_check(previous != null, path + " immediately previous revision reconstructs")
	if previous != null:
		var old := _registry(previous)
		_check(old.get_checkpoint_map_fingerprint() == source.fingerprint, path + " prior terrain has the exact active checkpoint fingerprint")
		old.free()
	registry.free()


func _verify_pad_ship(view: Node, registry: Node, center: Vector2i, site_id: String) -> void:
	var position: Vector2 = registry.grid_to_world(center)
	for model in ["cutlass", "buccaneer"]:
		var craft := {"craft_id": "site-verifier", "model_id": model}
		var payload := {"craft_id": craft.craft_id, "model_id": model, "state": "landed",
			"flight_heading_origin": position + Vector2(1024, 1024), "dropship_target_position": position}
		var projection: Dictionary = view.get_landed_craft_body_projection(craft, payload, position)
		var checked := PROFILE.from_projection(craft, projection)
		var footprint := BODY.new().cells_for_body(registry, craft, position, checked.get("profile", {}))
		_check(checked.ok and is_equal_approx(float(projection.get("model_scale", 0.0)), 0.88)
			and footprint.ok and LANDING.validate_cells(registry, footprint.blocked_cells).ok,
			site_id + " landable field-scale " + model)

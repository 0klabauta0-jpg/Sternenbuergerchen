extends SceneTree
## Grafikpass R3: data checks for maps/windbruch_outpost.json. Headless.
## Uses the game's own tile rules (allows_step), not the generator's copy.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const OUTPOST = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const PATH := "res://maps/windbruch_outpost.json"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("run")


func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)


func run() -> void:
	var map = MAP.load_from_file(PATH)
	check(map != null and not map.has_load_issue(), "map loads without a load issue")
	var tiles: Array = map.get_tiles()
	check(tiles.size() == 512 * 256, "all 131072 authored cells of the 512 x 256 region are valid tiles")
	check(map.get_grid_topology() == "hex_axial_v1" and map.get_tactical_grid_rules() == "hex_tactical_v1", "hex topology and tactical rules")
	check(map.get_terrain_height_rules() == TILE.EXPLICIT_HEIGHT_RULES and is_equal_approx(map.get_regional_height_step(), 1.125), "same explicit ramp rules with 1.125 physical step")
	var by_cell: Dictionary = {}
	var ramps := 0
	var solids := 0
	for tile in tiles:
		by_cell[tile.grid_position] = tile
		if TILE.is_explicit_ramp(tile): ramps += 1
		if String(tile.object_type_id) == "frontier_scene_solid": solids += 1
	check(ramps == 240, "seven authored and 34 regional ramps with 240 ramp cells")
	check(solids > 150, "buildings and large props reserve blocked cells")
	for marker_id in ["spawn_alpha", "spawn_bravo", "objective_point", "spawn_enemy_defense", "ship_return"]:
		check(map.has_marker(marker_id), "marker present: " + marker_id)

	# MissionSetup applies the outpost/inside collision owner after registering
	# the map. Validate that actual effective terrain rather than authored cells
	# alone; a runtime blocker or opened interior can change connectivity.
	var registry = REGISTRY.new()
	var iso: Dictionary = map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), iso.half_width, iso.half_height, map.get_grid_topology())
	for tile in tiles: registry.register_tile(tile)
	OUTPOST.apply_to_registry(map, registry)
	by_cell.clear()
	for tile in registry.get_all_tiles(): by_cell[tile.grid_position] = tile
	# Flood from the landing field with the game's step rule.
	var start = _tile_at_world(map, by_cell, map.get_marker_position("spawn_alpha"))
	var seen: Dictionary = {}
	if start != null:
		seen[start.grid_position] = true
		var queue: Array = [start]
		while not queue.is_empty():
			var current = queue.pop_back()
			for direction: Vector2i in HEX.DIRECTIONS:
				var next = by_cell.get(current.grid_position + direction)
				if next == null or seen.has(next.grid_position) or not next.walkable:
					continue
				if TILE.allows_step(current, next):
					seen[next.grid_position] = true
					queue.append(next)
	check(seen.size() > 4000, "most of the map is one connected walkable area (%d cells)" % seen.size())
	for marker_id: String in map.get_marker_ids():
		var tile = _tile_at_world(map, by_cell, map.get_marker_position(marker_id))
		check(tile != null and tile.walkable and seen.has(tile.grid_position), "marker reachable from the landing field: " + marker_id)
	for route_id: String in map.get_patrol_paths():
		var reachable := true
		for point in map.get_patrol_path(route_id):
			var tile = _tile_at_world(map, by_cell, Vector2(point.x, point.y) if point is Dictionary else point)
			reachable = reachable and tile != null and seen.has(tile.grid_position)
		check(reachable, "patrol route stays on reachable cells: " + route_id)
	var levels: Dictionary = {}
	for marker_id in ["spawn_alpha", "spawn_enemy_defense", "objective_point"]:
		levels[marker_id] = int(_tile_at_world(map, by_cell, map.get_marker_position(marker_id)).height_level)
	check(levels.spawn_alpha == 0 and levels.spawn_enemy_defense == 2 and levels.objective_point == 4, "landing field, yard and relay sit on three different levels")

	var presentation: Dictionary = map.get_place_presentation()
	var missing: Array = []
	var kit := 0
	var existing := 0
	for prop: Dictionary in presentation.get("props", []):
		var path := String(prop.get("path", ""))
		if not ResourceLoader.exists(path): missing.append(path)
		# N3 29.11.: Bausatz-Teile sind jetzt die neuen Tripo-Modelle (staubig, "dust": true)
		if bool(prop.get("dust", false)): kit += 1
		else: existing += 1
	check(missing.is_empty(), "every placed model exists (%s)" % str(missing))
	check(kit > 30 and existing >= 5, "new Tripo pieces plus remaining project models (%d / %d)" % [kit, existing])
	var pad_ids: Array = Array(presentation.get("pads", [])).map(func(entry: Dictionary) -> String: return String(entry.get("id", "")))
	check(pad_ids == ["fortified_pad_01", "windbruch_pad_02", "windbruch_pad_03", "templanon_pad"], "three existing pads and separate Templanon pad")
	for pad: Dictionary in presentation.get("pads", []):
		var flat := true
		for tile in tiles:
			var plane: Vector2 = HEX.axial_to_plane(Vector2(tile.grid_position))
			if absf(plane.x - float(pad.center[0])) < float(pad.size[0]) * 0.5 and absf(plane.y - float(pad.center[1])) < float(pad.size[1]) * 0.5:
				flat = flat and int(tile.height_level) == 0 and not TILE.is_explicit_ramp(tile)
		check(flat, "pad stands on flat level-0 ground: " + String(pad.name))
	# Campaign hook-up: the chapter-one job at this location validates against
	# this map with the project's own scenario validator.
	var scenario = load("res://scripts/mission/mission_scenario_data.gd").load_from_file("res://data/mission_scenarios/outpost_chip_recovery.json")
	check(scenario != null and String(scenario.map_file_path) == PATH, "outpost_chip_recovery points at this map")
	var report: Dictionary = scenario.validate(map) if scenario != null else {}
	check(bool(report.get("ok", report.get("valid", false))) or Array(report.get("errors", ["?"])).is_empty(), "scenario validates against the map: " + str(report).left(300))
	for marker_id in ["outpost_chip", "ship_return", "spawn_enemy_defense", "spawn_alpha", "objective_point"]:
		check(map.has_marker(marker_id), "scenario marker present: " + marker_id)
	print("WINDBRUCH_OUTPOST passed=%d failed=%d" % [passed, failed])
	registry.free()
	quit(0 if failed == 0 else 1)


func _tile_at_world(map, by_cell: Dictionary, world: Vector2):
	# Inverse of TerrainMapData._grid_to_world for the hex topology.
	var origin: Vector2 = map.get_grid_origin()
	var size: Dictionary = map.get_tile_size()
	var a: float = (world.x - origin.x) / float(size.half_width)
	var b: float = (world.y - origin.y) / float(size.half_height)
	var plane := Vector2((a + b) * 0.5, (b - a) * 0.5)
	return by_cell.get(HEX.round_axial(HEX.plane_to_axial(plane)))

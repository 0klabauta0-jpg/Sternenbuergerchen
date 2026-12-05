extends SceneTree
## Rebuilt Ground Mission 02 "Relay Ridge": data checks for maps/Ground_Mission02_128x128.json. Headless.
## Uses the game's own tile rules (allows_step), not the generator's copy.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const BLOCK = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PATH := "res://maps/Ground_Mission02_128x128.json"
const SCENARIO := "res://data/mission_scenarios/ground_mission02_128x128.json"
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
	check(tiles.size() == 128 * 128 and map.get_grid_size() == Vector2i(128, 128), "all 16384 cells of the 128 x 128 grid are valid tiles")
	check(String(map.get_terrain_visual_theme_id()) == "frontier_illustrated_v1", "frontier look instead of the old mixed theme")
	check(map.get_grid_topology() == "hex_axial_v1" and map.get_tactical_grid_rules() == "hex_tactical_v1", "hex topology and tactical rules")
	check(map.get_terrain_height_rules() == TILE.EXPLICIT_HEIGHT_RULES and is_equal_approx(map.get_regional_height_step(), 1.125), "same explicit ramp rules with 1.125 physical step")
	var by_cell: Dictionary = {}
	var ramps := 0
	var solids := 0
	var station_block := 0
	for tile in tiles:
		by_cell[tile.grid_position] = tile
		if TILE.is_explicit_ramp(tile): ramps += 1
		if String(tile.object_type_id) == "frontier_scene_solid": solids += 1
		if String(tile.type_id).begins_with("station_set") or String(tile.type_id).begins_with("modular_") or String(tile.object_type_id).begins_with("station_set"): station_block += 1
	_check_offset_rectangle(map, by_cell)
	check(ramps == 32,"four existing ramps and two new two-lane cliff paths retain 32 ramp cells")
	check(solids > 40, "buildings and large props reserve blocked cells")
	check(station_block == 0, "the old station-floor block is gone")
	for marker_id in ["spawn_alpha", "spawn_bravo", "objective_point", "objective_ridge_aa", "spawn_enemy_defense", "spawn_enemy_patrol", "spawn_enemy_air_defense"]:
		check(map.has_marker(marker_id), "marker present: " + marker_id)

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
	check(levels.spawn_alpha == 0 and levels.spawn_enemy_defense == 2 and levels.objective_point == 2, "landing field on low ground, defenders and relay objective on the plateau")
	check(by_cell.get(Vector2i(16, 104)) != null and by_cell[Vector2i(16, 104)].walkable and by_cell[Vector2i(109, 34)].walkable and by_cell[Vector2i(84, 82)].walkable, "spawn and objective cells of the old map stay walkable")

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
	check(kit > 20 and existing >= 1, "new Tripo pieces plus remaining project models (%d / %d)" % [kit, existing])
	var mesa_count := 0
	var clear_outpost_hulls := true
	var hulls: Array = BLOCK.hulls(map)
	for prop: Dictionary in presentation.get("props", []):
		if prop.get("asset") != "regional_plateau_01":
			continue
		mesa_count += 1
		var center := Vector2(float(prop.center[0]), float(prop.center[1]))
		var envelope := Vector2(14.56356, 14.33778) * float(prop.scale)
		var footprint := Rect2(center - envelope * 0.5, envelope)
		for hull: Dictionary in hulls:
			clear_outpost_hulls = clear_outpost_hulls and not footprint.intersects(hull.rect)
	check(mesa_count == 2 and clear_outpost_hulls, "both dark mesas stand outside the effective outpost and lift hulls")
	var pad_ids: Array = Array(presentation.get("pads", [])).map(func(entry: Dictionary) -> String: return String(entry.get("id", "")))
	check(pad_ids == ["gm02_pad_alpha", "gm02_pad_bravo", "shady_lab_pad", "relay_ridge_pad"], "both mission decks and both regional service decks")
	for pad: Dictionary in presentation.get("pads", []):
		var flat := true
		for tile in tiles:
			var plane: Vector2 = HEX.axial_to_plane(Vector2(tile.grid_position))
			if absf(plane.x - float(pad.center[0])) < float(pad.size[0]) * 0.5 and absf(plane.y - float(pad.center[1])) < float(pad.size[1]) * 0.5:
				flat = flat and int(tile.height_level) == 0 and not TILE.is_explicit_ramp(tile)
		check(flat, "pad stands on flat level-0 ground: " + String(pad.name))
	# The unchanged scenario validates against the rebuilt map with the project's own validator.
	var scenario = load("res://scripts/mission/mission_scenario_data.gd").load_from_file(SCENARIO)
	check(scenario != null and String(scenario.map_file_path) == PATH, "ground_mission02_128x128 points at this map")
	var report: Dictionary = scenario.validate(map) if scenario != null else {}
	check(bool(report.get("ok", report.get("valid", false))) or Array(report.get("errors", ["?"])).is_empty(), "scenario validates against the map: " + str(report).left(300))
	check(PackedStringArray(scenario.call("get_enemy_ids")).size() == 12 and Array(scenario.enemy_groups).size() == 3, "twelve enemies in three groups")
	print("GROUND_MISSION02_RELAY_RIDGE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


## KARTE_GM02_RECHTECK 05.12.2026: odd-r offset rectangle, plane x in [40, 168), rows 0..127.
## In the Iso view its edges run parallel to the building edges.
func _check_offset_rectangle(map, by_cell: Dictionary) -> void:
	const X0 := 40
	var rows_ok := true
	var max_level := 0
	for r in range(128):
		for col in range(128):
			rows_ok = rows_ok and by_cell.has(Vector2i(X0 - floori(r / 2.0) + col, r))
	for tile in by_cell.values():
		max_level = maxi(max_level, int(tile.height_level))
	check(rows_ok and by_cell.size() == 128 * 128, "every row r holds exactly q = 40 - floor(r/2) .. +127, no cell twice or lost")
	check(max_level <= 6, "heights stay within 0..6 (max %d)" % max_level)
	var inside := func(p: Vector2) -> bool: return p.x >= X0 - 0.5 and p.x < X0 + 127.5 and p.y >= 0.0 and p.y <= 0.5 * HEX.SQRT_THREE * 127.0
	var outside: Array = []
	for marker_id: String in map.get_marker_ids():
		if not inside.call(_plane_of_world(map, map.get_marker_position(marker_id))): outside.append(marker_id)
	for route_id: String in map.get_patrol_paths():
		for point in map.get_patrol_path(route_id):
			if not inside.call(_plane_of_world(map, Vector2(point.x, point.y) if point is Dictionary else point)): outside.append(route_id)
	var presentation: Dictionary = map.get_place_presentation()
	for prop: Dictionary in presentation.get("props", []):
		if not inside.call(Vector2(float(prop.center[0]), float(prop.center[1]))): outside.append(String(prop.asset))
	for pad: Dictionary in presentation.get("pads", []):
		var half := Vector2(float(pad.size[0]), float(pad.size[1])) * 0.5
		var c := Vector2(float(pad.center[0]), float(pad.center[1]))
		if not (inside.call(c - half) and inside.call(c + half)): outside.append(String(pad.id))
	check(outside.is_empty(), "markers, patrol points, props and pads lie inside the rectangle " + str(outside))
	# Seam: the old slanted edges (q = 0 / q = 127) no longer carry a rim wall; the new straight edges do.
	var old_edge := 0
	var old_raised := 0
	var new_edge := 0
	var new_raised := 0
	for cell: Vector2i in by_cell:
		var col := cell.x + floori(cell.y / 2.0) - X0
		var border := mini(mini(col, 127 - col), mini(cell.y, 127 - cell.y))
		if (cell.x == 0 or cell.x == 127) and border >= 8:
			old_edge += 1
			old_raised += 1 if int(by_cell[cell].height_level) > 0 else 0
		if (col == 0 or col == 127) and cell.y >= 2 and cell.y <= 125:
			new_edge += 1
			new_raised += 1 if int(by_cell[cell].height_level) >= 2 else 0
	check(old_edge > 40 and old_raised * 4 < old_edge, "no rim ridge left along the old slanted edges (%d of %d raised)" % [old_raised, old_edge])
	check(new_edge > 200 and new_raised == new_edge, "rim wall follows the new straight edges (%d of %d raised)" % [new_raised, new_edge])


func _plane_of_world(map, world: Vector2) -> Vector2:
	var origin: Vector2 = map.get_grid_origin()
	var size: Dictionary = map.get_tile_size()
	var a: float = (world.x - origin.x) / float(size.half_width)
	var b: float = (world.y - origin.y) / float(size.half_height)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


func _tile_at_world(map, by_cell: Dictionary, world: Vector2):
	# Inverse of TerrainMapData._grid_to_world for the hex topology.
	var origin: Vector2 = map.get_grid_origin()
	var size: Dictionary = map.get_tile_size()
	var a: float = (world.x - origin.x) / float(size.half_width)
	var b: float = (world.y - origin.y) / float(size.half_height)
	var plane := Vector2((a + b) * 0.5, (b - a) * 0.5)
	return by_cell.get(HEX.round_axial(HEX.plane_to_axial(plane)))

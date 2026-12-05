extends SceneTree
## Rebuilt Ground Mission 02 "Relay Ridge": data checks for maps/Ground_Mission02_128x128.json. Headless.
## Uses the game's own tile rules (allows_step), not the generator's copy.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const BLOCK = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PATH := "res://maps/Ground_Mission02_128x128.json"
const SCENARIO := "res://data/mission_scenarios/ground_mission02_128x128.json"
## GM02_WACHSEN_512X256 05.12.2026: odd-r rectangle, columns -152..359, rows -64..191; the old 128 x 128 one
## (columns 40..167, rows 0..127) sits in the middle without any shift.
const COL_MIN := -152
const ROW_MIN := -64
const COLS := 512
const ROWS := 256
const OLD_COL_MIN := 40
const OLD_SIZE := 128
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
	check(tiles.size() == COLS * ROWS and map.get_grid_size() == Vector2i(COLS, ROWS), "all 131072 cells of the 512 x 256 grid are valid tiles (%d)" % tiles.size())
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
	_check_grown_country(map, by_cell, seen)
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


## KARTE_GM02_RECHTECK / GM02_WACHSEN_512X256 05.12.2026: odd-r offset rectangle (Iso: edges parallel to the buildings).
func _check_offset_rectangle(map, by_cell: Dictionary) -> void:
	var rows_ok := true
	var max_level := 0
	for r in range(ROW_MIN, ROW_MIN + ROWS):
		for col in range(COLS):
			rows_ok = rows_ok and by_cell.has(Vector2i(COL_MIN - floori(r / 2.0) + col, r))
	for tile in by_cell.values():
		max_level = maxi(max_level, int(tile.height_level))
	check(rows_ok and by_cell.size() == COLS * ROWS, "every row r = -64..191 holds exactly q = -152 - floor(r/2) .. +511, no cell twice or lost")
	check(max_level <= 6, "heights stay within 0..6 (max %d)" % max_level)
	var inside := func(p: Vector2) -> bool: return p.x >= COL_MIN - 0.5 and p.x < COL_MIN + COLS - 0.5 and p.y >= 0.5 * HEX.SQRT_THREE * ROW_MIN and p.y <= 0.5 * HEX.SQRT_THREE * (ROW_MIN + ROWS - 1)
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
	for site: Dictionary in presentation.get("air_defense_landing_sites", []):
		if not inside.call(Vector2(float(site.center[0]), float(site.center[1]))): outside.append(String(site.id))
	check(outside.is_empty(), "markers, patrol points, props, pads and landing sites lie inside the rectangle " + str(outside))
	# Seam: the old 128 edges no longer carry a rim wall; the new straight edges do.
	var old_edge := 0
	var old_raised := 0
	var new_edge := 0
	var new_raised := 0
	for cell: Vector2i in by_cell:
		var col := cell.x + floori(cell.y / 2.0)
		var old_col := col - OLD_COL_MIN
		if old_col >= 0 and old_col < OLD_SIZE and cell.y >= 0 and cell.y < OLD_SIZE and (old_col == 0 or old_col == OLD_SIZE - 1 or cell.y == 0 or cell.y == OLD_SIZE - 1):
			old_edge += 1
			old_raised += 1 if int(by_cell[cell].height_level) > 0 else 0
		var new_col := col - COL_MIN
		var row := cell.y - ROW_MIN
		if ((new_col == 0 or new_col == COLS - 1) and row >= 2 and row <= ROWS - 3) or ((row == 0 or row == ROWS - 1) and new_col >= 2 and new_col <= COLS - 3):
			new_edge += 1
			new_raised += 1 if int(by_cell[cell].height_level) >= 2 else 0
	check(old_edge > 400 and old_raised * 10 < old_edge, "no rim ridge left along the old 128 edges (%d of %d raised)" % [old_raised, old_edge])
	check(new_edge > 1400 and new_raised == new_edge, "rim wall follows the new straight edges (%d of %d raised)" % [new_raised, new_edge])


## GM02_WACHSEN_512X256: the new country carries content, not only empty rim.
func _check_grown_country(map, by_cell: Dictionary, seen: Dictionary) -> void:
	var presentation: Dictionary = map.get_place_presentation()
	var sites_ok := Array(presentation.get("air_defense_landing_sites", [])).size() == 2
	for site: Dictionary in presentation.get("air_defense_landing_sites", []):
		sites_ok = sites_ok and seen.has(Vector2i(int(site.cell[0]), int(site.cell[1])))
	check(sites_ok, "both L2 landing sites are reachable on foot from the landing field")
	var outer := 0
	var route: Array = map.get_patrol_path("aussenkamm_route")
	for point in route:
		var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(_plane_of_world(map, Vector2(point.x, point.y) if point is Dictionary else point)))
		if not _in_old_rectangle(cell): outer += 1
	check(route.size() >= 8 and outer >= 4, "the red patrol's outer loop runs through the new country (%d of %d points outside the old map)" % [outer, route.size()])
	var scenario_text := FileAccess.get_file_as_string(SCENARIO)
	check(scenario_text.contains("\"patrol_path_id\": \"aussenkamm_route\""), "the scenario binds the red patrol to the outer loop")
	var wrecks := {}
	for prop: Dictionary in presentation.get("props", []):
		if prop.has("site"):
			var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(float(prop.center[0]), float(prop.center[1]))))
			if not _in_old_rectangle(cell) and by_cell.has(cell) and not by_cell[cell].walkable: wrecks[String(prop.site)] = true
	check(wrecks.size() == 3, "three wreck fields with blocked footprints in the new country " + str(wrecks.keys()))
	var reachable_new := 0
	for cell: Vector2i in seen:
		if not _in_old_rectangle(cell): reachable_new += 1
	check(reachable_new > 40000, "the new country is open to walk from the landing field (%d cells)" % reachable_new)


func _in_old_rectangle(cell: Vector2i) -> bool:
	var col := cell.x + floori(cell.y / 2.0) - OLD_COL_MIN
	return col >= 0 and col < OLD_SIZE and cell.y >= 0 and cell.y < OLD_SIZE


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

extends SceneTree
## Task GM01_MITTE_PLATEAUS_LICHTEN_2026_12_05: the centre between the buildings is an
## open yard with at most one mesa; the other central rocks sit at scale 1 on all four
## map sides. Markers and cell count stay as authored.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const PATHFINDER = preload("res://scripts/terrain/terrain_pathfinder.gd")
const LAYOUT = preload("res://scripts/terrain/frontier_gm01_layout.gd")
const AUTHORING = preload("res://scripts/tools/build_gm01_frontier.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const SOURCE := "res://maps/Ground_Mission01_32x32.json"
const MARKERS := {"objective_point": [-72, 740], "spawn_alpha": [-305, 568], "ship_return": [-305, 568],
	"spawn_bravo": [568, 1060], "spawn_enemy_defense": [-31, 816], "spawn_enemy_patrol": [399, 920]}
# Map plane spans x -24..71.5, z -21.7..62.4. A side band is the outer part of the map.
# The yard (LAYOUT.YARD_RECT) is x -2..55, z -9..40 between hall, habitat, both decks and the east hall.
const SIDES := {"west": Rect2(-24.0, -22.0, 20.0, 85.0), "east": Rect2(56.0, -22.0, 16.0, 85.0),
	"north": Rect2(-24.0, -22.0, 96.0, 16.0), "south": Rect2(-24.0, 46.0, 96.0, 17.0)}
const MIN_PER_SIDE := 2
# Open ground in front of the hall and beside landing deck 02, north of the old wall.
# Before the change both needed a detour around the western edge (85 and 104 steps).
const HALL_FRONT := Vector2i(12, -9)
const DECK_02 := Vector2i(32, -13)
const MAX_HALL_STEPS := 30
const MAX_DECK_STEPS := 36
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _run() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	_check(raw.tiles.size() == 9408 and int(raw.grid_size.x) == 96 and int(raw.grid_size.y) == 98, "GM01 keeps 9408 cells on 96 x 98")
	var markers_ok: bool = raw.markers.size() == MARKERS.size()
	for id: String in MARKERS:
		var marker: Dictionary = raw.markers.get(id, {})
		markers_ok = markers_ok and not marker.is_empty() and int(marker.x) == MARKERS[id][0] and int(marker.y) == MARKERS[id][1]
	_check(markers_ok and raw.patrol_paths.ground_patrol_route.size() == 4, "Mission markers and patrol route are unchanged")
	var tiles: Dictionary = {}
	for tile: Dictionary in raw.tiles:
		tiles[Vector2i(tile.grid_position.x, tile.grid_position.y)] = tile
	var pp: Dictionary = raw.place_presentation
	var moved: Array = LAYOUT.RELOCATED_PLATEAUS.keys()
	var owners_ok := true
	for key: String in ["rock_surface_cells", "rock_body_cells"]:
		for cell: Array in pp.get(key, []):
			owners_ok = owners_ok and String(cell[3]).get_slice("/", 0) not in moved
	for name: String in pp.get(LAYOUT.PLATEAU_LAYOUT_KEY, {}):
		owners_ok = owners_ok and name not in moved
	_check(owners_ok, "No saved mesa cap, body or 3x layout entry still names a moved rock")

	var stage := Node3D.new()
	root.add_child(stage)
	var facts: Dictionary = LAYOUT.build(stage, null, true, true, true, float(pp.terrain_relief_scale), true, pp.get(LAYOUT.PLATEAU_LAYOUT_KEY, {}))
	var geology: Node3D = facts.root.get_node("FrontierErodedGeology")
	var relocated: Array = facts.get("relocated_plateaus", [])
	_check(relocated.size() == moved.size() and moved.size() >= 8, "Layout relocates all %d listed rocks instead of deleting them" % moved.size())
	var in_yard: Array = []
	for blocker: Dictionary in facts.blockers:
		if blocker.kind == "geology" and LAYOUT.YARD_RECT.has_point(Rect2(blocker.rect).get_center()):
			in_yard.append(blocker.id)
	_check(in_yard.size() <= 1, "The yard %s holds at most one mesa (%s)" % [str(LAYOUT.YARD_RECT), str(in_yard)])
	var scale_ok := true
	var per_side := {"west": 0, "east": 0, "north": 0, "south": 0}
	var unsided: Array = []
	for entry: Dictionary in relocated:
		var group: Node3D = geology.get_node_or_null(NodePath(entry.name))
		scale_ok = scale_ok and group != null and group.scale.is_equal_approx(Vector3.ONE)
		var center: Vector2 = Rect2(entry.rect).get_center()
		var side := ""
		for name: String in SIDES:
			if side.is_empty() and Rect2(SIDES[name]).has_point(center):
				side = name
		if side.is_empty():
			unsided.append(entry.name)
		else:
			per_side[side] += 1
	_check(scale_ok, "Every moved rock keeps object scale 1")
	var sides_ok := unsided.is_empty()
	for side: String in per_side:
		sides_ok = sides_ok and int(per_side[side]) >= MIN_PER_SIDE
	_check(sides_ok, "Moved rocks spread over all four map sides %s (outside bands: %s)" % [str(per_side), str(unsided)])

	var kept_rock: Dictionary = {}
	for key: String in ["rock_surface_cells", "rock_body_cells"]:
		for cell: Array in pp.get(key, []):
			kept_rock[Vector2i(cell[0], cell[1])] = true
	var moved_ids: Array = relocated.map(func(entry: Dictionary) -> String: return entry.id)
	var new_ok := true
	var near_bad: Array = []
	var stale: Array = []
	for cell: Vector2i in tiles:
		var tile: Dictionary = tiles[cell]
		var point := HEX.axial_to_plane(Vector2(cell))
		var covering: Array = facts.blockers.filter(func(blocker: Dictionary) -> bool: return AUTHORING.footprint_contains(blocker, cell))
		var under_new := covering.any(func(blocker: Dictionary) -> bool: return blocker.id in moved_ids)
		if under_new:
			new_ok = new_ok and not bool(tile.walkable) and int(tile.height_level) == 0 and tile.get("object_type_id", "") == AUTHORING.SOLID_TYPE
		var guarded: bool = tile.surface_type == "road" or tile.has("ramp_direction")
		if guarded:
			for entry: Dictionary in relocated:
				if Rect2(entry.rect).grow(1.0).has_point(point):
					near_bad.append([cell, entry.name])
		var under_old := relocated.any(func(entry: Dictionary) -> bool: return AUTHORING.footprint_contains({"rect": entry.old_rect}, cell))
		if under_old and covering.is_empty() and not kept_rock.has(cell) and not (bool(tile.walkable) and int(tile.height_level) == 0):
			stale.append(cell)
		elif under_old and int(tile.height_level) > 0 and not kept_rock.has(cell):
			stale.append(cell)
	_check(new_ok, "Every hex under a moved rock is saved as level-0 solid ground like the generator stamps it")
	_check(near_bad.is_empty(), "No moved rock sits on or right beside a road or ramp %s" % str(near_bad.slice(0, 4)))
	_check(stale.is_empty(), "Former central cells are open ground with no leftover height %s" % str(stale.slice(0, 6)))
	var deck_ok := true
	for deck: Dictionary in pp.authored_landing_decks:
		var size := Vector2(deck.size[0], deck.size[1])
		var deck_rect := Rect2(Vector2(deck.center[0], deck.center[1]) - size * 0.5, size).grow(2.0)
		for entry: Dictionary in relocated:
			deck_ok = deck_ok and not deck_rect.intersects(Rect2(entry.rect))
	stage.free()

	var data = MAP.load_from_file(SOURCE)
	var registry: Node = REGISTRY.new()
	var tile_size: Dictionary = data.get_tile_size()
	registry.call("configure_iso_grid", data.get_grid_origin(), float(tile_size["half_width"]), float(tile_size["half_height"]), data.get_grid_topology())
	for tile in data.get_tiles():
		registry.call("register_tile", tile)
	var marker_ok := deck_ok
	for id: String in MARKERS:
		var cell: Vector2i = registry.call("world_to_grid", data.get_marker_position(id))
		for entry: Dictionary in relocated:
			marker_ok = marker_ok and not Rect2(entry.rect).grow(3.0).has_point(HEX.axial_to_plane(Vector2(cell)))
	_check(marker_ok, "No moved rock stands on or right in front of a marker, spawn or landing deck")
	var objective: Vector2i = registry.call("world_to_grid", data.get_marker_position("objective_point"))
	var finder = PATHFINDER.new()
	var hall: Array = finder.find_path(HALL_FRONT, objective, registry)
	var deck: Array = finder.find_path(DECK_02, objective, registry)
	_check(not hall.is_empty() and hall.size() - 1 <= MAX_HALL_STEPS, "Hall front reaches the objective through the yard (%d steps, max %d)" % [hall.size() - 1, MAX_HALL_STEPS])
	_check(not deck.is_empty() and deck.size() - 1 <= MAX_DECK_STEPS, "Landing deck 02 reaches the objective through the yard (%d steps, max %d)" % [deck.size() - 1, MAX_DECK_STEPS])
	registry.free()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)

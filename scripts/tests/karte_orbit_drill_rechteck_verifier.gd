extends SceneTree
## Task KARTE_ORBIT_DRILL_RECHTECK_2026_12_05: distress_orbit und fireteam_command_drill_24x24 als Offset-Rechteck (odd-r).
## Prueft je Karte: 24 x 24 versetzte Zeilen (q-Start col_min - floor(r/2)), kein Feld doppelt oder verloren,
## Layout-Kennung, Marker und Patrouillenpunkte unveraendert auf ihren Feldern und im Rechteck,
## Felder ausserhalb des alten Parallelogramms sind leerer Grundboden.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")

const COL_MIN := 6
const SIZE := 24
const MAPS := {
	"res://maps/distress_orbit.json": {
		"markers": {"spawn_alpha": Vector2i(3, 12), "spawn_bravo": Vector2i(20, 12), "objective_point": Vector2i(15, 12),
			"cutlass_contact": Vector2i(20, 12), "buccaneer_contact": Vector2i(15, 12)},
		"routes": {},
	},
	"res://maps/fireteam_command_drill_24x24.json": {
		"markers": {"spawn_alpha": Vector2i(4, 19), "spawn_bravo": Vector2i(6, 20), "spawn_enemy_drill": Vector2i(17, 8),
			"objective_point": Vector2i(14, 11), "drill_move_lane": Vector2i(8, 16), "drill_defend_area": Vector2i(11, 14),
			"drill_contact_line": Vector2i(13, 12), "drill_flank_north": Vector2i(10, 10), "drill_flank_south": Vector2i(13, 18)},
		"routes": {"enemy_drill_watch_route": [Vector2i(15, 8), Vector2i(14, 9), Vector2i(15, 10)],
			"enemy_drill_echo_route": [Vector2i(17, 7), Vector2i(18, 8), Vector2i(19, 7)],
			"enemy_drill_foxtrot_route": [Vector2i(19, 9), Vector2i(20, 10), Vector2i(18, 10)],
			"enemy_drill_golf_route": [Vector2i(21, 9), Vector2i(21, 11), Vector2i(20, 10)]},
	},
}

var _passed := 0
var _failed := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		print("FAIL: Zeitlimit")
		quit(2))
	call_deferred("_run")


func _world_to_cell(map, world: Vector2) -> Vector2i:
	var size: Dictionary = map.get_tile_size()
	var origin: Vector2 = map.get_grid_origin()
	var a: float = (world.x - origin.x) / float(size.get("half_width", 64.0))
	var b: float = (world.y - origin.y) / float(size.get("half_height", 32.0))
	var axial: Vector2 = HEX.plane_to_axial(Vector2((a + b) * 0.5, (b - a) * 0.5))
	return Vector2i(roundi(axial.x), roundi(axial.y))


func _check_map(path: String, expected: Dictionary) -> void:
	var name := path.get_file().get_basename()
	var map = MAP.load_from_file(path)
	_check(map != null and not map.has_load_issue(), "%s laedt" % name)
	if map == null:
		return
	_check(map.get_grid_topology() == "hex_axial_v1", "%s bleibt hex_axial_v1" % name)
	_check(Vector2i(map.get_grid_size()) == Vector2i(SIZE, SIZE), "%s meldet 24 x 24" % name)
	var cells := {}
	var duplicates := 0
	var wrong_row := 0
	var dirty_new := 0
	for tile in map.get_tiles():
		var cell: Vector2i = tile.grid_position
		if cells.has(cell):
			duplicates += 1
		cells[cell] = true
		var start := COL_MIN - floori(cell.y / 2.0)
		if cell.y < 0 or cell.y >= SIZE or cell.x < start or cell.x >= start + SIZE:
			wrong_row += 1
		if cell.x < 0 or cell.x >= SIZE:
			if tile.type_id != "ground_flat" or not tile.walkable or tile.blocks_los or tile.cover_value != 0 or tile.height_level != 0 or not String(tile.object_type_id).is_empty():
				dirty_new += 1
	_check(map.get_tiles().size() == SIZE * SIZE and cells.size() == SIZE * SIZE, "%s hat 576 verschiedene Felder (%d)" % [name, cells.size()])
	_check(duplicates == 0, "%s hat keine doppelten Felder (%d)" % [name, duplicates])
	_check(wrong_row == 0, "%s: jede Zeile r liegt genau in q %d - floor(r/2) .. +23 (%d abweichend)" % [name, COL_MIN, wrong_row])
	var missing := 0
	for r in SIZE:
		var start := COL_MIN - floori(r / 2.0)
		for q in range(start, start + SIZE):
			if not cells.has(Vector2i(q, r)):
				missing += 1
	_check(missing == 0, "%s: kein Rechteckfeld fehlt (%d)" % [name, missing])
	_check(dirty_new == 0, "%s: neue Randfelder sind leerer Grundboden (%d abweichend)" % [name, dirty_new])
	_check(String(map.get_authoring_dictionary("place_world").get("layout", "")) == "odd_r_offset", "%s traegt layout odd_r_offset" % name)
	var markers: Dictionary = expected.markers
	for marker_id in markers:
		var record: Dictionary = map.get_marker_record(marker_id)
		var cell := _world_to_cell(map, Vector2(record.get("position", Vector2(-99999, -99999))))
		_check(not record.is_empty() and cell == markers[marker_id] and cells.has(cell), "%s: Marker %s auf %s im Rechteck (%s)" % [name, marker_id, str(markers[marker_id]), str(cell)])
	var routes: Dictionary = expected.routes
	var paths: Dictionary = map.get_patrol_paths()
	_check(paths.size() == routes.size(), "%s: %d Patrouillen" % [name, routes.size()])
	for route_id in routes:
		var points: Array = Array(paths.get(route_id, []))
		var got: Array = []
		for point in points:
			got.append(_world_to_cell(map, Vector2(point)))
		var inside := got.all(func(c): return cells.has(c))
		_check(got == Array(routes[route_id]) and inside, "%s: Route %s unveraendert im Rechteck %s" % [name, route_id, str(got)])


func _run() -> void:
	for path in MAPS:
		_check_map(path, MAPS[path])
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

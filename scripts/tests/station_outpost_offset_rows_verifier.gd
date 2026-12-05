extends SceneTree
## KARTE_STATIONEN_RECHTECK_2026_12_05: Stationskarten sind Offset-Rechtecke (odd-r), Inhalt vollstaendig im Rechteck.
## Liest nur die Karten-JSONs, braucht keinen Import.

const SQRT_THREE: float = 1.7320508075688772
const SPECS: Array = [
	# Pfad, col_min, Spalten, Zeilen, Station/Fabrik/Gebaeude-Eintraege vor der Umformung
	["res://maps/station_outpost_64x64.json", 16, 64, 64, 478],
	["res://maps/station_outpost_192x192.json", 16, 242, 192, 4814],
]
const SCENARIO_PATH: String = "res://data/mission_scenarios/station_route_one_screen_multiplayer_drill.json"

var passed: int = 0
var failed: int = 0


func _init() -> void:
	for spec: Array in SPECS:
		_check_map(spec[0], spec[1], spec[2], spec[3], spec[4])
	_check_scenario_cells()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
		print("PASS: " + message)
	else:
		failed += 1
		print("FAIL: " + message)


func _load(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _row_range(r: int, col_min: int, cols: int) -> Vector2i:
	var start: int = col_min - floori(r / 2.0)
	return Vector2i(start, start + cols - 1)


func _pixel_to_cell(data: Dictionary, x: float, y: float) -> Vector2i:
	var origin: Dictionary = data.get("grid_origin", {})
	var tile_size: Dictionary = data.get("tile_size", {})
	var dx: float = x - float(origin.get("x", 0.0))
	var dy: float = y - float(origin.get("y", 0.0))
	var hw: float = float(tile_size.get("half_width", 64.0))
	var hh: float = float(tile_size.get("half_height", 32.0))
	var gx: float = (dy / hh + dx / hw) * 0.5
	var gy: float = (dy / hh - dx / hw) * 0.5
	return _plane_to_cell(gx, gy)


func _plane_to_cell(px: float, pz: float) -> Vector2i:
	var r: float = 2.0 * pz / SQRT_THREE
	return _round_axial(px - 0.5 * r, r)


func _round_axial(qf: float, rf: float) -> Vector2i:
	var x: float = qf
	var z: float = rf
	var y: float = -x - z
	var rx: int = roundi(x)
	var ry: int = roundi(y)
	var rz: int = roundi(z)
	var ex: float = absf(rx - x)
	var ey: float = absf(ry - y)
	var ez: float = absf(rz - z)
	if ex > ey and ex > ez:
		rx = -ry - rz
	elif ey > ez:
		ry = -rx - rz
	else:
		rz = -rx - ry
	return Vector2i(rx, rz)


func _is_content(value: String) -> bool:
	return value.begins_with("station_") or value.begins_with("factory_") or value.begins_with("frontier_")


func _check_map(path: String, col_min: int, cols: int, rows: int, content_expected: int) -> void:
	var name: String = path.get_file().get_basename()
	var data: Dictionary = _load(path)
	_check(not data.is_empty(), name + " laedt als JSON")
	if data.is_empty():
		return
	var world: Dictionary = data.get("place_world", {})
	_check(String(world.get("layout", "")) == "odd_r_offset", name + " ist als versetzte Zeilen (odd_r_offset) markiert")
	_check(int(data.grid_size.x) == cols and int(data.grid_size.y) == rows, name + " grid_size %dx%d" % [cols, rows])

	var cells: Dictionary = {}
	var duplicates: int = 0
	var outside: int = 0
	var content: int = 0
	var old_parallelogram_q_max: int = 63 if rows == 64 else 191
	var seam_bad: int = 0
	for tile: Dictionary in data.get("tiles", []):
		var cell := Vector2i(int(tile.grid_position.x), int(tile.grid_position.y))
		if cells.has(cell):
			duplicates += 1
		cells[cell] = tile
		var span: Vector2i = _row_range(cell.y, col_min, cols)
		if cell.y < 0 or cell.y >= rows or cell.x < span.x or cell.x > span.y:
			outside += 1
		for key in ["type_id", "object_type_id"]:
			if _is_content(String(tile.get(key, ""))):
				content += 1
		var is_new: bool = cell.x < 0 or cell.x > old_parallelogram_q_max
		if is_new and (int(tile.get("height_level", 0)) != 0 or String(tile.get("edge_type", "none")) != "none"):
			seam_bad += 1
	_check(cells.size() == cols * rows, name + " hat genau %d Felder (%d)" % [cols * rows, cells.size()])
	_check(duplicates == 0, name + " hat keine doppelten Felder (%d)" % duplicates)
	_check(outside == 0, name + " hat kein Feld ausserhalb des Offset-Rechtecks (%d)" % outside)
	var missing: int = 0
	for r in range(rows):
		var span: Vector2i = _row_range(r, col_min, cols)
		for q in range(span.x, span.y + 1):
			if not cells.has(Vector2i(q, r)):
				missing += 1
	_check(missing == 0, name + " jede Zeile ist lueckenlos gefuellt (fehlend %d)" % missing)
	_check(content == content_expected, name + " alle Stations-, Fabrik- und Gebaeudeeintraege erhalten (%d/%d)" % [content, content_expected])
	_check(seam_bad == 0, name + " neue Randfelder liegen auf Hoehe 0 ohne Hang/Klippe (%d)" % seam_bad)

	var lost: Array = []
	for marker_id in Dictionary(data.get("markers", {})):
		var marker: Dictionary = data.markers[marker_id]
		if not cells.has(_pixel_to_cell(data, float(marker.x), float(marker.y))):
			lost.append("marker:" + String(marker_id))
	for path_id in Dictionary(data.get("patrol_paths", {})):
		for point: Dictionary in data.patrol_paths[path_id]:
			if not cells.has(_pixel_to_cell(data, float(point.x), float(point.y))):
				lost.append("patrol:" + String(path_id))
	var presentation: Dictionary = data.get("place_presentation", {})
	for pad: Dictionary in presentation.get("pads", []):
		var center: Array = pad.center
		var half: Array = [float(pad.size[0]) * 0.5, float(pad.size[1]) * 0.5]
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			if not cells.has(_plane_to_cell(float(center[0]) + corner.x * half[0], float(center[1]) + corner.y * half[1])):
				lost.append("pad:" + String(pad.get("name", "")))
	for prop: Dictionary in presentation.get("props", []):
		for grid: Array in prop.get("reserved_grids", []):
			if not cells.has(Vector2i(int(grid[0]), int(grid[1]))):
				lost.append("prop:" + String(prop.get("building_id", "")))
	for key in Dictionary(presentation.get("building_authoring", {}).get("base_tiles", {})):
		var parts: PackedStringArray = String(key).split(",")
		if not cells.has(Vector2i(int(parts[0]), int(parts[1]))):
			lost.append("base_tile:" + String(key))
	var layout: Dictionary = presentation.get("station_module_layout", {})
	for region: Dictionary in layout.get("regions", []):
		var b: Array = region.floor_boundary
		for cell in [Vector2i(int(b[0]), int(b[1])), Vector2i(int(b[2]), int(b[1])), Vector2i(int(b[0]), int(b[3])), Vector2i(int(b[2]), int(b[3]))]:
			if not cells.has(cell):
				lost.append("region:" + String(region.id))
	_check(lost.is_empty(), name + " Marker, Patrouillen, Pads, Props, Grundfelder und Stationsregionen liegen im Rechteck " + str(lost.slice(0, 6)))


func _check_scenario_cells() -> void:
	var map_data: Dictionary = _load("res://maps/station_outpost_192x192.json")
	var cells: Dictionary = {}
	for tile: Dictionary in map_data.get("tiles", []):
		cells[Vector2i(int(tile.grid_position.x), int(tile.grid_position.y))] = true
	var text: String = FileAccess.get_file_as_string(SCENARIO_PATH)
	var regex := RegEx.create_from_string("\"door_cells\":\\s*\\[([^\\]]*)\\]")
	var cell_regex := RegEx.create_from_string("\"x\":\\s*(-?\\d+),\\s*\"y\":\\s*(-?\\d+)")
	var count: int = 0
	var ok: bool = true
	for match in regex.search_all(text):
		for cell_match in cell_regex.search_all(match.get_string(1)):
			count += 1
			ok = ok and cells.has(Vector2i(int(cell_match.get_string(1)), int(cell_match.get_string(2))))
	_check(count > 0 and ok, "Szenario-Tuerzellen (%d) liegen auf der 192er-Karte" % count)

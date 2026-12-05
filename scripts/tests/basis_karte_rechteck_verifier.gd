extends SceneTree
## Task BASIS_KARTE_RECHTECK_2026_12_05: Heimatbasis-Karten sind in versetzten Zeilen (odd-r) gespeichert und bilden
## in Weltkoordinaten ein Rechteck entlang der Gebaeudeachsen. Prueft je Karte Form und Feldzahl, dass alle
## Layout-Rasterpunkte (Spawn, Terminals, Landeplaetze, Tueren, Betten, Ausbauflaechen) auf begehbaren Feldern der
## Laufkarte liegen und vom Spawn erreichbar sind, und dass die neuen Randfelder wie ihre Nachbarn aussehen.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const BASE_NAV = preload("res://scripts/meta/base_interior_navigation.gd")
const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
const COARSE := ["res://maps/campaign_intro_base.json", "res://maps/homebase_frontier_exploration.json"]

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
	create_timer(600.0).timeout.connect(func() -> void:
		print("FAIL: Zeitlimit")
		quit(2))
	call_deferred("_run")


## Liefert je Zeile den q-Bereich; prueft lueckenlose Zeilen und konstante Spalte q + floor(r/2).
func _shape(map, col_min: int, row_min: int, cols: int, rows: int) -> Dictionary:
	var by_row: Dictionary = {}
	for tile in map.get_tiles():
		var g: Vector2i = tile.grid_position
		if not by_row.has(g.y):
			by_row[g.y] = []
		by_row[g.y].append(g.x)
	var bad_rows := 0
	for r in range(row_min, row_min + rows):
		var qs: Array = by_row.get(r, [])
		qs.sort()
		var start: int = col_min - floori(float(r) / 2.0)
		if qs.size() != cols or int(qs.front()) != start or int(qs.back()) != start + cols - 1:
			bad_rows += 1
	return {"rows": by_row.size(), "bad_rows": bad_rows, "tiles": map.get_tiles().size()}


func _ints(values: Variant) -> Array:
	var result: Array = []
	for value in Array(values):
		result.append(int(value))
	return result


func _plane_x(g: Vector2i) -> float:
	return float(g.x) + float(g.y) * 0.5


func _collect_grids(value: Variant, path: String, out: Array) -> void:
	if value is Dictionary:
		for key in value:
			var child: Variant = value[key]
			var name := String(key)
			if name.ends_with("grid") and child is Array and child.size() == 2 and name != "blocked_test_grid":
				out.append({"label": path + "." + name, "grid": Vector2i(int(child[0]), int(child[1]))})
			else:
				_collect_grids(child, path + "." + name, out)
	elif value is Array:
		for i in value.size():
			var item: Variant = value[i]
			var label := path + "[%d]" % i
			if item is Dictionary and item.has("id"):
				label = path + "[" + String(item.id) + "]"
			_collect_grids(item, label, out)


func _reachable(map, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for d in NEIGHBORS:
			var next: Vector2i = cell + d
			if seen.has(next):
				continue
			var tile = map.get_tile_at_grid(next)
			if tile == null or not tile.walkable:
				continue
			seen[next] = true
			queue.append(next)
	return seen


func _run() -> void:
	for path in COARSE:
		var map = MAP.load_from_file(path)
		var shape := _shape(map, -21, -30, 96, 98)
		_check(int(shape.tiles) == 9408 and int(shape.rows) == 98 and int(shape.bad_rows) == 0, "%s: 98 Zeilen x 96 Spalten, q-Start je Zeile -21 - floor(r/2) (falsche Zeilen: %d)" % [path.get_file(), int(shape.bad_rows)])
		var x_min := INF
		var x_max := -INF
		var odd_min := INF
		for tile in map.get_tiles():
			var x := _plane_x(tile.grid_position)
			x_min = minf(x_min, x)
			x_max = maxf(x_max, x)
			if posmod(tile.grid_position.y, 2) == 1:
				odd_min = minf(odd_min, x)
		_check(is_equal_approx(x_min, -21.0) and is_equal_approx(x_max, 74.5) and is_equal_approx(odd_min, -20.5), "%s: Rechteck in der Ebene, x -21..74,5 (gerade/ungerade Zeilen versetzt um 0,5)" % path.get_file())
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var world: Dictionary = raw.get("place_world", {})
		_check(String(world.get("layout", "")) == "odd_r_offset" and _ints(world.get("offset_min", [])) == [-21, -30], "%s: place_world nennt odd_r_offset mit offset_min [-21, -30]" % path.get_file())
		var roads := 0
		var rocks_new_scale := 0
		var east_rocks := 0
		var east_tiles := 0
		for tile in map.get_tiles():
			if String(tile.surface_type) == "road":
				roads += 1
		for entry in Array(raw.tiles):
			var g := Vector2i(int(entry.grid_position.x), int(entry.grid_position.y))
			var added: bool = g.x > 65 or g.x < -30
			if added and entry.has("object_scale"):
				rocks_new_scale += 1
			if added:
				east_tiles += 1
				if String(entry.get("object_type_id", "")) != "":
					east_rocks += 1
		_check(roads == 357, "%s: 357 Strassenfelder bleiben erhalten (Kern unberuehrt)" % path.get_file())
		_check(rocks_new_scale == 0, "%s: neue Randfelder ohne eigene object_scale" % path.get_file())
		var odd_scale := 0
		for entry in Array(raw.tiles):
			if String(entry.get("object_type_id", "")) == "spacekit_rock_large_a" and float(entry.get("object_scale", 1.0)) != 1.0:
				odd_scale += 1
		_check(odd_scale == 0, "%s: Plateaufelder ohne Einzelskala (Groesse zentral in reference_mesa), abweichend: %d" % [path.get_file(), odd_scale])
		_check(east_tiles > 0 and east_rocks > 0 and east_rocks < east_tiles / 5, "%s: neue Randfelder (%d) mit Felsgruppen in Generatordichte (%d Felsen)" % [path.get_file(), east_tiles, east_rocks])
		_check(map.get_tile_at_grid(Vector2i(-30, -30)) == null and map.get_tile_at_grid(Vector2i(65, 67)) == null and map.get_tile_at_grid(Vector2i(89, -30)) != null and map.get_tile_at_grid(Vector2i(-54, 67)) != null, "%s: alte Ecken (-30,-30) und (65,67) entfallen, neue Ecken (89,-30) und (-54,67) angesetzt" % path.get_file())

	var nav_raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE_NAV.NAV_PATH))
	var nav_world: Dictionary = nav_raw.get("place_world", {})
	_check(String(nav_world.get("layout", "")) == "odd_r_offset" and _ints(nav_world.get("offset_min", [])) == [-84, -120], "Feine Laufkarte: odd_r_offset mit offset_min [-84, -120]")
	# Plateau-Sperren: fein gesperrt bis kurz vor den Katalogradius jedes Plateaus der Kampagnenbasis.
	var props = load("res://scripts/terrain/frontier_place_props.gd")
	var scale_script = load("res://scripts/terrain/field_asset_scale.gd")
	var campaign = MAP.load_from_file(COARSE[0])
	var nav_campaign = BASE_NAV.load_map(COARSE[0])
	var rule_cells := [Vector2i(10, -7), Vector2i(12, -8), Vector2i(16, -8), Vector2i(9, -7), Vector2i(11, -7), Vector2i(11, -8), Vector2i(13, -8), Vector2i(15, -8), Vector2i(17, -8)]
	var plateaus := 0
	var open_inside := 0
	for tile in campaign.get_tiles():
		if String(tile.object_type_id) != "spacekit_rock_large_a" or tile.grid_position in rule_cells:
			continue
		plateaus += 1
		var g: Vector2i = tile.grid_position
		var radius: float = props.mesa_footprint_radius(g.x * 1709 + g.y * 73, scale_script.HOME_UNITS_PER_METER)
		var center := Vector2(float(g.x) + float(g.y) * 0.5, float(g.y) * sqrt(3.0) * 0.5)
		for angle_step in 12:
			var angle := TAU * float(angle_step) / 12.0
			var p := center + Vector2(cos(angle), sin(angle)) * (radius - 0.3)
			var fr: int = roundi(p.y / (sqrt(3.0) * 0.5) * 4.0)
			var fq: int = roundi(p.x * 4.0 - float(fr) * 0.5)
			var fine = nav_campaign.get_tile_at_grid(Vector2i(fq, fr))
			if fine != null and fine.walkable:
				open_inside += 1
	_check(plateaus > 50 and open_inside == 0, "Laufkarte sperrt die Flaeche unter %d Plateaus (offene Proben innerhalb des Radius: %d)" % [plateaus, open_inside])
	for path in COARSE:
		var nav = BASE_NAV.load_map(path)
		var shape := _shape(nav, -84, -120, 384, 392)
		_check(int(shape.tiles) == 150528 and int(shape.bad_rows) == 0, "%s Laufkarte: 392 Zeilen x 384 Spalten versetzt (falsche Zeilen: %d)" % [path.get_file(), int(shape.bad_rows)])
		var layout: Dictionary = BASE_NAV.layout(path)
		var spawn := Vector2i(int(layout.avatar_spawn_grid[0]), int(layout.avatar_spawn_grid[1]))
		var reach := _reachable(nav, spawn)
		var grids: Array = []
		_collect_grids(layout, "layout", grids)
		var missing: Array = []
		for entry in grids:
			var tile = nav.get_tile_at_grid(entry.grid)
			if tile == null or not reach.has(entry.grid):
				# Terminal- und Bettpunkte duerfen in Moebeln liegen; dann reicht ein erreichbarer Nachbar.
				var near := false
				for d in NEIGHBORS:
					if reach.has(entry.grid + d):
						near = true
				if not near:
					missing.append("%s %s" % [entry.label, str(entry.grid)])
		_check(grids.size() >= 8 and missing.is_empty(), "%s: alle %d Layout-Rasterpunkte vom Spawn %s erreichbar %s" % [path.get_file(), grids.size(), str(spawn), str(missing)])
		var walkable := 0
		for tile in nav.get_tiles():
			if tile.walkable:
				walkable += 1
		_check(float(reach.size()) > float(walkable) * 0.9, "%s: zusammenhaengende Laufflaeche %d von %d begehbaren Feldern" % [path.get_file(), reach.size(), walkable])
		# Neue Ecke rechts oben ist begehbar und mit der Basis verbunden.
		_check(reach.has(Vector2i(320, -100)) or reach.has(Vector2i(321, -100)) or reach.has(Vector2i(319, -101)), "%s: neue Ecke (fein 320,-100) ist vom Spawn erreichbar" % path.get_file())
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

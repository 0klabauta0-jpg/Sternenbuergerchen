extends RefCounted
## Weltraum P1: gesaete Asteroidenfelder als reine Ortsgeometrie (kein Spielstand). Muster wie orbit_approach_layout.build_cached:
## einmal je Bereich bauen, Ergebnis geteilt und NUR LESEN. Gleicher Samen + gleiche Daten = gleiches Feld (auch im Mehrspieler).
## Zellen im Ergebnis sind axial (wie Flug, Radar und Fussabdruecke); "offset" nur fuer Zeichnung und Datenpflege.
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const ORBIT = preload("res://scripts/mission/orbit_approach_layout.gd")
const DATA_PATH := "res://data/space/asteroid_fields.json"
const REVISION := "asteroid_field_v1"
const SIZES := ["klein", "mittel", "gross"]
const SIZE_RANK := {"klein":1, "mittel":2, "gross":3}
## Freihalten: Planetenbogen samt Anflugzone oben und Eintrittsband unten.
const TOP_FREE_ROWS := 12

static var _definitions: Dictionary = {}
static var _definitions_loaded := false
static var _cache: Dictionary = {}
static var _empty: Dictionary = {"ok":true, "empty":true, "blocked":{}, "scatter":{}, "rocks":[], "row_starts":PackedInt32Array()}

## Felddefinition je Orbitbereich ("orbit_approach:<koerper>") oder leer.
static func definition_for_area(area_id: String) -> Dictionary:
	_load_definitions()
	for field_id: String in _definitions:
		var entry: Dictionary = _definitions[field_id]
		if String(entry.get("area_id", "")) == area_id:
			var copy := entry.duplicate(true)
			copy["field_id"] = field_id
			return copy
	return {}

## Gecachtes Feld des Bereichs; ohne Feld ein geteiltes leeres Ergebnis (ok, empty). NUR LESEN.
static func build_cached_for_area(area_id: String) -> Dictionary:
	if _cache.has(area_id): return _cache[area_id]
	var definition := definition_for_area(area_id)
	var result: Dictionary = _empty if definition.is_empty() else build(definition)
	if bool(result.get("ok", false)): _cache[area_id] = result
	return result

static func clear_cache() -> void:
	_cache.clear()
	_definitions.clear()
	_definitions_loaded = false

static func _load_definitions() -> void:
	if _definitions_loaded: return
	_definitions_loaded = true
	if not FileAccess.file_exists(DATA_PATH): return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if raw is Dictionary and raw.get("fields") is Dictionary: _definitions = raw.fields

## Reine Funktion: baut das Feld aus einer Definition. Keine Dateizugriffe, keine Zufallsquelle ausser dem Samen.
static func build(definition: Dictionary) -> Dictionary:
	var bounds := _rect(definition.get("bounds_offset"))
	if bounds.size.x <= 0 or bounds.size.y <= 0: return {"ok":false, "reason":"invalid_bounds"}
	var map_rect := Rect2i(Vector2i.ZERO, ORBIT.MAP_SIZE)
	var safe := Rect2i(0, TOP_FREE_ROWS, ORBIT.MAP_SIZE.x, ORBIT.ENTRY_BAND.position.y - TOP_FREE_ROWS)
	bounds = bounds.intersection(map_rect).intersection(safe)
	if bounds.size.x <= 0 or bounds.size.y <= 0: return {"ok":false, "reason":"invalid_bounds"}
	var spacing := maxi(1, int(definition.get("spacing_hex", 3)))
	var jitter := clampi(int(definition.get("jitter_hex", 1)), 0, spacing)
	var density := clampf(float(definition.get("density", 0.0)), 0.0, 1.0)
	var max_rocks := maxi(0, int(definition.get("max_rocks", 100000)))
	var radii := {"klein":0, "mittel":1, "gross":2}
	var raw_radii: Variant = definition.get("size_radius_hex", {})
	if raw_radii is Dictionary:
		for size: String in SIZES:
			if raw_radii.has(size): radii[size] = clampi(int(raw_radii[size]), 0, 4)
	var mix := _size_mix(definition.get("size_mix", {}))
	var lanes := _lanes(definition.get("lanes", []))
	var anchor := _plane_of(_pair(definition.get("station_anchor_offset"), Vector2i(-100000, -100000)))
	var clearance := float(definition.get("station_clearance_hex", 0.0))
	var scatter_zones := _zones(definition.get("scatter_zones", []))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(definition.get("seed", 0))
	var rocks: Array = []
	var blocked := {}
	var y := bounds.position.y
	while y < bounds.end.y:
		var x := bounds.position.x
		while x < bounds.end.x:
			# Jede Kandidatenzelle zieht immer dieselbe Anzahl Zufallszahlen: das Feld haengt so nur vom Samen und den Daten ab.
			var roll := rng.randf()
			var jx := rng.randi_range(-jitter, jitter)
			var jy := rng.randi_range(-jitter, jitter)
			var size_roll := rng.randf()
			var variant := rng.randi_range(0, 4)
			var rotation := rng.randf_range(-PI, PI)
			var scale := rng.randf_range(0.85, 1.2)
			x += spacing
			if roll >= density or rocks.size() >= max_rocks: continue
			var offset := Vector2i(x - spacing + jx, y + jy)
			if not bounds.has_point(offset): continue
			var size := _pick_size(mix, size_roll)
			var radius: int = radii[size]
			var plane := _plane_of(offset)
			if plane.distance_to(anchor) < clearance + radius + 1.0: continue
			if _near_lane(plane, lanes, radius): continue
			if _in_zones(plane, scatter_zones, radius + 1.0): continue
			var axial := GRID.from_offset(offset)
			var cells := _disc(axial, radius)
			var fits := true
			for cell: Vector2i in cells:
				if not bounds.has_point(GRID.to_offset(cell)): fits = false; break
			if not fits: continue
			for cell: Vector2i in cells:
				var current: String = String(blocked.get(cell, ""))
				if current.is_empty() or SIZE_RANK[size] > SIZE_RANK[current]: blocked[cell] = size
			rocks.append({"cell":axial, "offset":offset, "plane":plane, "size":size, "radius":radius, "variant":variant, "rotation":rotation, "scale":scale})
		y += spacing
	rocks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.offset.y < b.offset.y or (a.offset.y == b.offset.y and a.offset.x < b.offset.x))
	# row_starts[r] = erster Brocken mit Zeile >= r (Zeichnen nur des sichtbaren Ausschnitts ohne Volldurchlauf).
	var row_starts := PackedInt32Array()
	row_starts.resize(ORBIT.MAP_SIZE.y + 1)
	var index := 0
	for row in range(ORBIT.MAP_SIZE.y + 1):
		while index < rocks.size() and int(rocks[index].offset.y) < row: index += 1
		row_starts[row] = index
	var scatter := {}
	var debris: Array = []
	var debris_rate := clampf(float(definition.get("scatter_debris_per_cell", 0.0)), 0.0, 1.0)
	for zone: Dictionary in scatter_zones:
		var center_offset: Vector2i = zone.offset
		var r := int(ceil(float(zone.radius)))
		for cell: Vector2i in _disc(GRID.from_offset(center_offset), r):
			var off := GRID.to_offset(cell)
			if not map_rect.has_point(off) or blocked.has(cell) or scatter.has(cell): continue
			if _plane_of(off).distance_to(zone.plane) > float(zone.radius): continue
			scatter[cell] = true
	var scatter_cells: Array = scatter.keys()
	scatter_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for cell: Vector2i in scatter_cells:
		if rng.randf() < debris_rate:
			debris.append({"plane":_plane_of(GRID.to_offset(cell)) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)), "size":rng.randf_range(0.12, 0.3)})
	return {"ok":true, "empty":false, "revision":REVISION, "field_id":String(definition.get("field_id", "")),
		"area_id":String(definition.get("area_id", "")), "name":String(definition.get("name", "")),
		"seed":int(definition.get("seed", 0)), "bounds_offset":bounds, "blocked":blocked, "scatter":scatter,
		"rocks":rocks, "row_starts":row_starts, "debris":debris, "scatter_zones":scatter_zones,
		"collision":Dictionary(definition.get("collision", {})).duplicate(true),
		"scatter_rules":Dictionary(definition.get("scatter", {})).duplicate(true)}

## Brockenzellen (axial) im Umkreis eines Punktes; fuer die Radar-/Sichtpruefung (begrenzt, unabhaengig von der Brockenzahl).
static func opaque_cells_near(field: Dictionary, center_plane: Vector2, radius_hex: int) -> Array:
	var result: Array = []
	var blocked: Dictionary = field.get("blocked", {})
	if blocked.is_empty(): return result
	var center: Vector2i = GRID.HEX.round_axial(GRID.HEX.plane_to_axial(center_plane))
	for cell: Vector2i in _disc(center, radius_hex):
		if blocked.has(cell): result.append(cell)
	return result

## Erste Brockenzelle auf der Linie (mit Seitenrand in Feldern) oder Vector2i(INT_MIN,...) wenn frei. Kursvorschau.
static func first_rock_on_line(field: Dictionary, from_plane: Vector2, to_plane: Vector2, margin: int = 1) -> Dictionary:
	var blocked: Dictionary = field.get("blocked", {})
	if blocked.is_empty(): return {"hit":false}
	var start: Vector2i = GRID.HEX.round_axial(GRID.HEX.plane_to_axial(from_plane))
	var end: Vector2i = GRID.HEX.round_axial(GRID.HEX.plane_to_axial(to_plane))
	for cell: Vector2i in GRID.HEX.line(start, end):
		for probe: Vector2i in _disc(cell, margin):
			if blocked.has(probe): return {"hit":true, "cell":probe, "line_cell":cell}
	return {"hit":false}

## Aufprallschaden als Anteil der Rumpfkapazitaet aus der Geschwindigkeit (Datenwerte "collision").
static func impact_fraction(collision: Dictionary, speed: float) -> float:
	var creep := float(collision.get("creep_speed", 1.0))
	var full := maxf(creep + 0.001, float(collision.get("full_speed", 3.5)))
	var low := float(collision.get("creep_damage_fraction", 0.03))
	var high := float(collision.get("full_speed_damage_fraction", 1.0))
	if speed >= full and bool(collision.get("full_speed_destroys", true)): return 1.0
	var t := clampf((speed - creep) / (full - creep), 0.0, 1.0)
	return clampf(lerpf(low, high, pow(t, float(collision.get("damage_exponent", 1.5)))), 0.0, 1.0)

static func _disc(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for q in range(-radius, radius + 1):
		for r in range(maxi(-radius, -q - radius), mini(radius, -q + radius) + 1):
			cells.append(center + Vector2i(q, r))
	return cells

static func _plane_of(offset: Vector2i) -> Vector2:
	return GRID.HEX.axial_to_plane(Vector2(GRID.from_offset(offset)))

static func _pair(value: Variant, fallback: Vector2i) -> Vector2i:
	if value is Array and value.size() == 2 and typeof(value[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(value[1]) in [TYPE_INT, TYPE_FLOAT]:
		return Vector2i(int(value[0]), int(value[1]))
	return fallback

static func _rect(value: Variant) -> Rect2i:
	if value is Array and value.size() == 4:
		for item in value:
			if typeof(item) not in [TYPE_INT, TYPE_FLOAT]: return Rect2i()
		return Rect2i(int(value[0]), int(value[1]), int(value[2]), int(value[3]))
	return Rect2i()

static func _size_mix(value: Variant) -> Array:
	var weights: Array = []
	var total := 0.0
	for size: String in SIZES:
		var w := maxf(0.0, float(value.get(size, 0.0))) if value is Dictionary else 0.0
		total += w
		weights.append(w)
	if total <= 0.0: return [[1.0, "klein"]]
	var running := 0.0
	var result: Array = []
	for i in SIZES.size():
		running += weights[i] / total
		result.append([running, SIZES[i]])
	return result

static func _pick_size(mix: Array, roll: float) -> String:
	for entry: Array in mix:
		if roll < float(entry[0]): return String(entry[1])
	return String(mix[-1][1])

static func _lanes(value: Variant) -> Array:
	var lanes: Array = []
	if not value is Array: return lanes
	for lane in value:
		if not lane is Dictionary or not lane.get("points") is Array: continue
		var points := PackedVector2Array()
		for p in lane.points: points.append(_plane_of(_pair(p, Vector2i.ZERO)))
		if points.size() >= 2: lanes.append({"points":points, "half_width":float(lane.get("half_width_hex", 3.0))})
	return lanes

static func _near_lane(plane: Vector2, lanes: Array, radius: int) -> bool:
	for lane: Dictionary in lanes:
		var points: PackedVector2Array = lane.points
		for i in range(points.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(plane, points[i], points[i + 1])
			if plane.distance_to(closest) < float(lane.half_width) + radius + 0.5: return true
	return false

static func _zones(value: Variant) -> Array:
	var zones: Array = []
	if not value is Array: return zones
	for zone in value:
		if not zone is Dictionary: continue
		var offset := _pair(zone.get("center"), Vector2i(-1, -1))
		var radius := float(zone.get("radius_hex", 0.0))
		if offset.x < 0 or radius <= 0.0: continue
		zones.append({"offset":offset, "plane":_plane_of(offset), "radius":radius})
	return zones

static func _in_zones(plane: Vector2, zones: Array, margin: float) -> bool:
	for zone: Dictionary in zones:
		if plane.distance_to(zone.plane) < float(zone.radius) + margin: return true
	return false

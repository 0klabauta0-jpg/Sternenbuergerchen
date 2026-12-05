extends RefCounted
## Ground air defence on a real landing approach: builds the input of the pure
## resolver scripts/combat/air_defense_engagement.gd from map data and turns its
## result into a landing outcome and an AirAssetStatus snapshot.
## Contract: docs/dev/ground_air_defense_engagement_contract.md
## Task: docs/tasks/FLUGABWEHR_ANSCHLUSS_2026_11_14.md,
## docs/tasks/FLUGABWEHR_ANFLUGSTIL_REPARATUR_2026_11_15.md (approach style, repair)
## Pure static helpers: no state, no scene. The mission controller commits the
## snapshot through SimulationRoot's air_asset_status_update effect.

const AD = preload("res://scripts/combat/air_defense_engagement.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const CATALOG = preload("res://scripts/mission/space_component_catalog.gd")
const SYSTEMS = preload("res://scripts/tactical/space_component_systems.gd")
const AIR_ASSET_STATUS = preload("res://scripts/mission/air_asset_status.gd")
const SAMPLE_STEP_HEX := 4.0
const APPROACH_PROFILE := "normal"
const DEFAULT_MODEL := "cutlass"
const OUTCOME_NONE := "none"
const OUTCOME_PRESSED_ON := "pressed_on"
const OUTCOME_BROKE_OFF := "broke_off"
const OUTCOME_DESTROYED := "destroyed_forced_break_off"
## Approach style per mission craft (task FLUGABWEHR_ANFLUGSTIL_REPARATUR_2026_11_15).
const STYLE_CAUTIOUS := "vorsichtig"
const STYLE_NORMAL := "normal"
const STYLE_AGGRESSIVE := "aggressiv"
const APPROACH_STYLES: PackedStringArray = ["vorsichtig", "normal", "aggressiv"]
const DEFAULT_APPROACH_STYLE := STYLE_NORMAL
const STYLE_LABELS := {"vorsichtig": "Vorsichtig", "normal": "Normal", "aggressiv": "Aggressiv"}
const STYLE_TOOLTIPS := {
	"vorsichtig": "Tiefflug unter dem Radar; Landung genauer (Streukreis x 0,75).",
	"normal": "Normale Flughöhe.",
	"aggressiv": "Normale Flughöhe; Landung ungenauer (Streukreis x 1,5).",
}
## Approach path per mission craft (task LA, 2026-11-22): the second axis next to the style.
## Numbers live in data/combat/air_defense_units.json "approach_paths"; a missing block
## makes every path behave like "normal". Normal never changes a result.
const PATH_STEEP := "steil"
const PATH_NORMAL := "normal"
const PATH_LOW := "tief"
const APPROACH_PATHS: PackedStringArray = ["steil", "normal", "tief"]
const DEFAULT_APPROACH_PATH := PATH_NORMAL
const PATH_LABELS := {"steil": "Steil", "normal": "Normal", "tief": "Tief"}
const PATH_FLIGHT_NAMES := {"steil": "Steilflug", "normal": "Normalflug", "tief": "Tiefflug"}
const OUTCOME_ACCIDENT := "accident"
const CRAFT_TYPE_FIGHTER := "fighter"
const DEFAULT_PILOT_SKILL := 0.5
## Steil: a battery's volley outside its kept window sees the ship this far away, i.e. not at all.
const OUTSIDE_WINDOW_RANGE := 100000


static func plane_to_cell(plane: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(plane))


## Fractional axial grid position (TerrainRegistry.world_to_grid_float) to plane.
static func axial_to_plane(axial: Vector2) -> Vector2:
	return HEX.axial_to_plane(axial)


## Every map prop whose asset is an air-defence unit id is one vehicle.
## height_at: Callable(Vector2i) -> int, 0 outside the map.
static func vehicles_from_props(props: Array, height_at: Callable) -> Array:
	var units: Dictionary = Dictionary(AD.definition().get("units", {}))
	var result: Array = []
	for prop_variant in props:
		if typeof(prop_variant) != TYPE_DICTIONARY:
			continue
		var prop: Dictionary = prop_variant
		var unit_id: String = String(prop.get("asset", ""))
		var center: Variant = prop.get("center")
		if not units.has(unit_id) or typeof(center) != TYPE_ARRAY or Array(center).size() < 2:
			continue
		var cell: Vector2i = plane_to_cell(Vector2(float(center[0]), float(center[1])))
		result.append({"instance_id": "%s@%d,%d" % [unit_id, cell.x, cell.y], "unit_id": unit_id, "cell": cell, "ground_level": int(height_at.call(cell))})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a.instance_id) < String(b.instance_id))
	return result


## Crew from the scenario's air-defence enemy group (fit counts as the scenario
## runtime gates read them). known = false: no authoring or group, inert scenery.
static func crew_state(tactical_authoring: Dictionary, enemy_group_fit_counts: Dictionary) -> Dictionary:
	var group_id: String = String(Dictionary(tactical_authoring.get("air_asset_risk", {})).get("enemy_group_id", "")).strip_edges()
	if group_id.is_empty() or not enemy_group_fit_counts.has(group_id):
		return {"known": false, "crew_ready": false, "group_id": group_id, "fit_count": 0}
	var fit_count: int = int(enemy_group_fit_counts.get(group_id, 0))
	return {"known": true, "crew_ready": fit_count > 0, "group_id": group_id, "fit_count": fit_count}


## Straight line in plane coordinates, one sample every step hex cells, plus the LZ.
static func approach_samples(start_plane: Vector2, lz_plane: Vector2, step: float = SAMPLE_STEP_HEX) -> Array:
	var samples: Array = []
	var length: float = start_plane.distance_to(lz_plane)
	var direction: Vector2 = (lz_plane - start_plane).normalized() if length > 0.0 else Vector2.ZERO
	for index in range(int(floor(length / step)) + 1):
		samples.append(start_plane + direction * step * float(index))
	if samples.is_empty() or Vector2(samples[-1]).distance_to(lz_plane) > 0.001:
		samples.append(lz_plane)
	return samples


## A4 Schritt 5 "Tiefflug umfliegt Massive". Entwurf: plan-massive-a4-20261129.md Abschnitt C, Entscheidung Bjoern 29.11. 12:20:
## letzte Strecke ueber dem eigenen LZ-Massiv ungedeckt, sonst umfliegen; Umweg ueber max_detour_factor -> ueberfliegen.
## Nur der Pfad "tief" (Daten approach_paths.paths.tief: avoid_massifs, max_detour_factor). Das Flugbild im Spiel bleibt gerade.
const ROUTE_STRAIGHT := "straight"
const ROUTE_DETOUR := "detour"
const ROUTE_OVERFLOWN := "overflown"
const ROUTE_MARGIN_FIELDS := 60
const ROUTE_CHECK_STEP := 0.25
## Radius des Kreises um ein Feld, der das ganze Sechseck deckt (Mittelpunkt bis Ecke, mit Spiel).
const ROUTE_FIELD_RADIUS := 0.5784
const DEFAULT_MAX_DETOUR_FACTOR := 1.6
const ROUTE_LABEL_OVERFLOWN := "Massiv überflogen"
const ROUTE_MAX_BOX_CELLS := 16000000


## Where the straight plane segment a -> b meets blocked fields: Vector2(first, last) = distance along the segment of the first and
## the last blocked field (-1, -1 = none). A field counts as met when the segment comes closer than the field's circumscribed circle
## (ROUTE_FIELD_RADIUS) to its centre: so no sliver of a field corner slips through. stop_at_first: stop at the first one (clear test).
static func _scan_segment(a: Vector2, b: Vector2, blocked: Callable, stop_at_first: bool = false) -> Vector2:
	var length: float = a.distance_to(b)
	var direction: Vector2 = (b - a) / length if length > 0.0 else Vector2.ZERO
	var count: int = int(ceil(length / ROUTE_CHECK_STEP))
	var checked: Dictionary = {}
	var first: float = -1.0
	var last: float = -1.0
	var previous := Vector2i(2147483647, 2147483647)
	for index in range(count + 1):
		var middle: Vector2i = plane_to_cell(a.lerp(b, float(index) / float(maxi(count, 1))))
		if middle == previous:
			continue
		previous = middle
		for k in range(-1, 6):
			var cell: Vector2i = middle if k < 0 else middle + HEX.DIRECTIONS[k]
			if checked.has(cell):
				continue
			checked[cell] = true
			if not bool(blocked.call(cell)):
				continue
			var centre: Vector2 = axial_to_plane(Vector2(cell))
			var along: float = clampf((centre - a).dot(direction), 0.0, length)
			if (a + direction * along).distance_to(centre) > ROUTE_FIELD_RADIUS:
				continue
			if first < 0.0 or along < first:
				first = along
			last = maxf(last, along)
			if stop_at_first:
				return Vector2(first, last)
	return Vector2(first, last)


static func _segment_clear(a: Vector2, b: Vector2, blocked: Callable) -> bool:
	return _scan_segment(a, b, blocked, true).x < 0.0


static func _heap_push(heap: PackedInt64Array, key: int) -> void:
	heap.append(key)
	var i: int = heap.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if heap[parent] <= heap[i]:
			break
		var swap: int = heap[parent]
		heap[parent] = heap[i]
		heap[i] = swap
		i = parent


static func _heap_pop(heap: PackedInt64Array) -> int:
	var top: int = heap[0]
	var last: int = heap[heap.size() - 1]
	heap.resize(heap.size() - 1)
	var size: int = heap.size()
	if size > 0:
		heap[0] = last
		var i: int = 0
		while true:
			var left: int = 2 * i + 1
			if left >= size:
				break
			var child: int = left
			if left + 1 < size and heap[left + 1] < heap[left]:
				child = left + 1
			if heap[i] <= heap[child]:
				break
			var swap: int = heap[i]
			heap[i] = heap[child]
			heap[child] = swap
			i = child
	return top


## A* over hex cells in the box around both cells (plus margin; outside the map every cell is free, the caller's
## blocked callable decides). Fixed tie rule: lowest f, then lowest distance to the goal, then lowest box index,
## neighbours in HEX.DIRECTIONS order: the same input always gives the same path. [] = no way.
static func _astar_cells(from_cell: Vector2i, to_cell: Vector2i, blocked: Callable, margin: int) -> Array:
	var q0: int = mini(from_cell.x, to_cell.x) - margin
	var r0: int = mini(from_cell.y, to_cell.y) - margin
	var width: int = absi(from_cell.x - to_cell.x) + 2 * margin + 1
	var height: int = absi(from_cell.y - to_cell.y) + 2 * margin + 1
	var total: int = width * height
	if total <= 0 or total >= ROUTE_MAX_BOX_CELLS:
		return []
	var g := PackedInt32Array()
	g.resize(total)
	g.fill(-1)
	var parent := PackedInt32Array()
	parent.resize(total)
	parent.fill(-1)
	var state := PackedByteArray() # 0 unknown, 1 free, 2 blocked
	state.resize(total)
	var closed := PackedByteArray()
	closed.resize(total)
	var start_index: int = (from_cell.y - r0) * width + (from_cell.x - q0)
	var goal_index: int = (to_cell.y - r0) * width + (to_cell.x - q0)
	var heap := PackedInt64Array()
	g[start_index] = 0
	_heap_push(heap, ((mini(HEX.distance(from_cell, to_cell), 4095) * 4096 + mini(HEX.distance(from_cell, to_cell), 4095)) << 24) | start_index)
	while heap.size() > 0:
		var key: int = _heap_pop(heap)
		var index: int = key & 0xFFFFFF
		if closed[index] == 1:
			continue
		closed[index] = 1
		if index == goal_index:
			var cells: Array = []
			var walk: int = goal_index
			while walk != -1:
				cells.append(Vector2i(q0 + walk % width, r0 + walk / width))
				walk = parent[walk]
			cells.reverse()
			return cells
		var cell := Vector2i(q0 + index % width, r0 + index / width)
		for direction in HEX.DIRECTIONS:
			var next: Vector2i = cell + direction
			var nq: int = next.x - q0
			var nr: int = next.y - r0
			if nq < 0 or nr < 0 or nq >= width or nr >= height:
				continue
			var next_index: int = nr * width + nq
			if closed[next_index] == 1:
				continue
			if state[next_index] == 0:
				state[next_index] = 2 if (next_index != goal_index and bool(blocked.call(next))) else 1
			if state[next_index] == 2:
				continue
			var cost: int = g[index] + 1
			if g[next_index] != -1 and cost >= g[next_index]:
				continue
			g[next_index] = cost
			parent[next_index] = index
			var to_goal: int = mini(HEX.distance(next, to_cell), 4095)
			_heap_push(heap, (((cost + to_goal) * 4096 + to_goal) << 24) | next_index)
	return []


## Samples every step plane units along a polyline (arc length), the last one is its end (the LZ).
static func polyline_samples(points: Array, step: float = SAMPLE_STEP_HEX) -> Array:
	var samples: Array = [Vector2(points[0])]
	var next_at: float = step
	var walked: float = 0.0
	for index in range(1, points.size()):
		var a: Vector2 = Vector2(points[index - 1])
		var b: Vector2 = Vector2(points[index])
		var length: float = a.distance_to(b)
		while length > 0.0 and next_at <= walked + length + 0.000001:
			samples.append(a.lerp(b, clampf((next_at - walked) / length, 0.0, 1.0)))
			next_at += step
		walked += length
	if Vector2(samples[-1]).distance_to(Vector2(points[-1])) > 0.001:
		samples.append(Vector2(points[-1]))
	return samples


static func polyline_length(points: Array) -> float:
	var total: float = 0.0
	for index in range(1, points.size()):
		total += Vector2(points[index - 1]).distance_to(Vector2(points[index]))
	return total


## Tiefflug route. is_no_fly: Callable(Vector2i) -> bool (blocked fields); allowed: Callable(Vector2i) -> bool or an
## empty Callable (fields that may be flown over although they are no-fly, i.e. the LZ's own massif).
## options: step (measuring points, default 4), max_detour_factor (default 1.6), margin (default 60 fields).
## Straight line first, checked field by field: without a no-fly field on it the result is exactly the old
## straight samples. Otherwise A* around the obstacle, smoothed, a measuring point every step fields, last = LZ.
## A way longer than max_detour_factor x the straight line, or no way: the straight line (flown over, as before).
## Result: mode (straight / detour / overflown), reason, label (display text, "" = nothing to say), detour_fields,
## waypoints (planes), samples (planes), length, straight_length.
static func approach_route(start_plane: Vector2, lz_plane: Vector2, is_no_fly: Callable, allowed: Callable = Callable(), options: Dictionary = {}) -> Dictionary:
	var step: float = float(options.get("step", SAMPLE_STEP_HEX))
	var max_detour: float = float(options.get("max_detour_factor", DEFAULT_MAX_DETOUR_FACTOR))
	var margin: int = int(options.get("margin", ROUTE_MARGIN_FIELDS))
	var straight_length: float = start_plane.distance_to(lz_plane)
	var result := {"mode": ROUTE_STRAIGHT, "reason": "", "label": "", "detour_fields": 0, "waypoints": [start_plane, lz_plane], "straight_length": straight_length, "length": straight_length}
	var blocked: Callable = func(cell: Vector2i) -> bool:
		return bool(is_no_fly.call(cell)) and not (allowed.is_valid() and bool(allowed.call(cell)))
	var span: Vector2 = _scan_segment(start_plane, lz_plane, blocked)
	if span.x < 0.0:
		result["samples"] = approach_samples(start_plane, lz_plane, step)
		return result
	# A* only between a point margin fields before the first and one margin fields after the last blocked field on the line
	# (the line itself is free before and after): the box is the two points plus margin on every side.
	var direction: Vector2 = (lz_plane - start_plane) / straight_length if straight_length > 0.0 else Vector2.ZERO
	var point_a: Vector2 = start_plane + direction * maxf(0.0, span.x - float(margin))
	var point_b: Vector2 = start_plane + direction * minf(straight_length, span.y + float(margin))
	var cells: Array = _astar_cells(plane_to_cell(point_a), plane_to_cell(point_b), blocked, margin)
	var points: Array = []
	if not cells.is_empty():
		# Pull the string tight: from each corner to the farthest cell it still sees over free fields.
		var vertices: Array = [axial_to_plane(Vector2(Vector2i(cells[0])))]
		var corner: int = 0
		while corner < cells.size() - 1:
			var far: int = cells.size() - 1
			var corner_plane: Vector2 = axial_to_plane(Vector2(Vector2i(cells[corner])))
			while far > corner + 1 and not _segment_clear(corner_plane, axial_to_plane(Vector2(Vector2i(cells[far]))), blocked):
				far -= 1
			vertices.append(axial_to_plane(Vector2(Vector2i(cells[far]))))
			corner = far
		points = [start_plane]
		for point in [point_a] + vertices + [point_b, lz_plane]:
			if Vector2(point).distance_to(Vector2(points[-1])) > 0.001:
				points.append(Vector2(point))
		# Guard: every piece of the finished way must be free (a start or LZ inside a blocked field has no way).
		for index in range(1, points.size()):
			if not _segment_clear(points[index - 1], points[index], blocked):
				points = []
				break
	var length: float = polyline_length(points) if not points.is_empty() else INF
	if points.is_empty() or length > straight_length * max_detour:
		result["mode"] = ROUTE_OVERFLOWN
		result["reason"] = "no_route" if points.is_empty() else "detour_too_long"
		result["label"] = ROUTE_LABEL_OVERFLOWN
		result["samples"] = approach_samples(start_plane, lz_plane, step)
		if not points.is_empty():
			result["length"] = length
			result["detour_fields"] = ceili(length - straight_length)
		return result
	result["mode"] = ROUTE_DETOUR
	result["waypoints"] = points
	result["length"] = length
	result["detour_fields"] = maxi(ceili(length - straight_length), 1)
	result["label"] = "umflogen (+%d Felder)" % int(result.detour_fields)
	result["samples"] = polyline_samples(points, step)
	return result


## approach_route for a MassifLayout (scripts/terrain/massif_layout.gd): every massif field is no-fly, except the massif
## the LZ stands on (the last stretch over it is flown at the LZ terrace height + 1 and stays visible, see build_volleys).
## Result of approach_route plus lz_massif (index or -1) and over_lz_massif (a measuring point lies over that massif).
static func approach_route_for_layout(start_plane: Vector2, lz_plane: Vector2, layout: Variant, options: Dictionary = {}) -> Dictionary:
	var lz_massif: int = int(layout.massif_at(plane_to_cell(lz_plane)))
	var no_fly: Callable = func(cell: Vector2i) -> bool: return int(layout.massif_at(cell)) >= 0
	var allowed: Callable = Callable()
	if lz_massif >= 0:
		allowed = func(cell: Vector2i) -> bool: return int(layout.massif_at(cell)) == lz_massif
	var route: Dictionary = approach_route(start_plane, lz_plane, no_fly, allowed, options)
	var over: bool = false
	if lz_massif >= 0:
		for sample in Array(route.samples):
			if int(layout.massif_at(plane_to_cell(Vector2(sample)))) == lz_massif:
				over = true
				break
	route["lz_massif"] = lz_massif
	route["over_lz_massif"] = over
	if over and String(route.get("label", "")).is_empty():
		route["label"] = ROUTE_LABEL_OVERFLOWN
	return route


## Ship ground level for the volleys: over the LZ's own massif the ship flies at the LZ terrace level (or the field, where
## that is higher), so low profile = terrace + 1. Everything else: the map's own level.
static func lifted_ground(height_at: Callable, layout: Variant, lz_massif: int, lz_level: int) -> Callable:
	return func(cell: Vector2i) -> int:
		var level: int = int(height_at.call(cell))
		if lz_massif >= 0 and int(layout.massif_at(cell)) == lz_massif:
			return maxi(level, lz_level)
		return level


## Terrain cover on the approach (task FLUGABWEHR_DECKUNG_ANFLUG_2026_12_05): data block "terrain_cover"
## (enabled, mount_levels, sample_step_hex). rules: optional replacement of the whole data file (tests).
static func cover_rules(rules: Dictionary = {}) -> Dictionary:
	var source: Dictionary = rules if not rules.is_empty() else AD.definition()
	return Dictionary(source.get("terrain_cover", {}))


## Is the sight line checked on this path? The data block switches it on for every path; a path's own
## terrain_masking (tief) keeps it on without the block.
static func cover_enabled(path_data: Dictionary, rules: Dictionary = {}) -> bool:
	return bool(path_data.get("terrain_masking", false)) or bool(cover_rules(rules).get("enabled", false))


## Probe step along the approach (hex fields): the path's own sample_step_hex, else terrain_cover's, else SAMPLE_STEP_HEX.
static func sample_step_for(path_data: Dictionary, rules: Dictionary = {}) -> float:
	return float(path_data.get("sample_step_hex", cover_rules(rules).get("sample_step_hex", SAMPLE_STEP_HEX)))


## Static sight line over the map's height levels (no physics): at every field strictly between the two cells the
## straight line has the height lerp(from_height, to_height, t); a field whose height level lies ABOVE it covers.
## Equal height is an edge the line grazes: clear. Heights in terrain levels (level x level height on both sides).
static func sight_line_clear(from_cell: Vector2i, to_cell: Vector2i, from_height: float, to_height: float, height_at: Callable) -> bool:
	var line: Array[Vector2i] = HEX.line(from_cell, to_cell)
	var last: int = line.size() - 1
	for index in range(1, last):
		var line_height: float = lerpf(from_height, to_height, float(index) / float(last))
		if float(height_at.call(line[index])) > line_height + 0.000001:
			return false
	return true


## One volley per sample. Line of sight is true unless terrain_masking is set (data block terrain_cover
## or path "tief"): then every contact in reach is checked with sight_line_clear against the map's
## height levels, between the weapon mount and the ship's flight height.
static func build_volleys(vehicles: Array, samples: Array, height_at: Callable, crew_ready: bool, profile_id: String = APPROACH_PROFILE, terrain_masking: bool = false, silenced: Dictionary = {}, ship_ground_at: Callable = Callable()) -> Array:
	var volleys: Array = []
	for index in range(samples.size()):
		var cell: Vector2i = plane_to_cell(Vector2(samples[index]))
		# ship_ground_at (optional): ground level the SHIP flies over (LZ massif lifted); the terrain reader below keeps the real map heights.
		var ship_ground: int = int((ship_ground_at if ship_ground_at.is_valid() else height_at).call(cell))
		var contacts: Dictionary = {}
		for vehicle in vehicles:
			var range_hex: int = HEX.distance(Vector2i(vehicle.cell), cell)
			var height_delta: int = AD.height_delta_levels(ship_ground, profile_id, int(vehicle.ground_level))
			var contact := {"unit_id": String(vehicle.unit_id), "range_hex": range_hex, "height_delta_levels": height_delta, "has_line_of_sight": true, "crew_ready": crew_ready}
			if terrain_masking:
				var in_reach: bool = range_hex <= reach_hex(String(vehicle.unit_id))
				contact["in_reach"] = in_reach
				contact["in_weapon_range"] = in_weapon_range(String(vehicle.unit_id), range_hex)
				if in_reach:
					var mount: float = float(int(vehicle.ground_level) + AD.mount_levels())
					contact["has_line_of_sight"] = sight_line_clear(Vector2i(vehicle.cell), cell, mount, mount + float(height_delta), height_at)
			# Steil: this battery's volleys before its kept window do not see the ship (and lose its track).
			if Dictionary(silenced.get(String(vehicle.instance_id), {})).has(index):
				contact["range_hex"] = OUTSIDE_WINDOW_RANGE
				contact["outside_window"] = true
			contacts[String(vehicle.instance_id)] = contact
		volleys.append({"cell": cell, "contacts": contacts})
	return volleys


## Distance (hex cells) at which the unit can shoot: between its minimum and maximum weapon range.
static func in_weapon_range(unit_id: String, range_hex: int) -> bool:
	var unit_data: Dictionary = AD.unit(unit_id)
	return float(range_hex) >= float(unit_data.get("weapon_min_range_hex", 0)) and float(range_hex) <= float(unit_data.get("weapon_range_hex", 0))


## Farthest distance (hex cells) at which the unit can notice a ship at all.
static func reach_hex(unit_id: String) -> int:
	var unit_data: Dictionary = AD.unit(unit_id)
	return maxi(int(unit_data.get("sight_range_hex", 0)), int(unit_data.get("radar_range_hex", 0)))


## Known style or "" for an unknown value (commands reject "", stored state falls back).
static func normalize_style(approach_style: String) -> String:
	var style: String = approach_style.strip_edges().to_lower()
	return style if APPROACH_STYLES.has(style) else ""


## Unknown or empty style behaves as "normal".
static func sanitize_style(approach_style: String) -> String:
	var style: String = normalize_style(approach_style)
	return style if not style.is_empty() else DEFAULT_APPROACH_STYLE


static func profile_for_style(approach_style: String) -> String:
	return "low" if sanitize_style(approach_style) == STYLE_CAUTIOUS else APPROACH_PROFILE


static func decision_for_style(approach_style: String) -> String:
	# Alle drei Stile fliegen unter Beschuss weiter; abgebrochen wird erst, wenn der Rumpf unter die Grenze des Stils faellt
	# (AD.break_off_hull_fraction: vorsichtig 65 %, normal 50 %, aggressiv 10 %). Der Stil steuert sonst nur Flugprofil
	# (profile_for_style) und Streukreis der Landung (lz_radius_factor_for_style).
	return AD.DECISION_PRESS_ON


## Landing scatter radius factor per style from data "lz_radius_factor_by_style"
## (vorsichtig 0.75, normal 1.0, aggressiv 1.5); 1.0 for a missing entry or block.
static func lz_radius_factor_for_style(approach_style: String) -> float:
	var factors: Dictionary = Dictionary(AD.definition().get("lz_radius_factor_by_style", {}))
	return float(factors.get(sanitize_style(approach_style), 1.0))


## Known path or "" for an unknown value (commands reject "", stored state falls back).
static func normalize_path(approach_path: String) -> String:
	var path: String = approach_path.strip_edges().to_lower()
	return path if APPROACH_PATHS.has(path) else ""


## Unknown or empty path behaves as "normal".
static func sanitize_path(approach_path: String) -> String:
	var path: String = normalize_path(approach_path)
	return path if not path.is_empty() else DEFAULT_APPROACH_PATH


## Arrival mode per mission craft (task LB): its own axis next to path and style, no fourth path.
## "land" = as before (touch down, troop leaves); "circle" = stays airborne over the landing zone.
const ARRIVAL_LAND := "land"
const ARRIVAL_CIRCLE := "circle"
const ARRIVAL_MODES: PackedStringArray = ["land", "circle"]
const DEFAULT_ARRIVAL_MODE := ARRIVAL_LAND
const ARRIVAL_LABELS := {"land": "Landen", "circle": "Kreisen"}
const ARRIVAL_CIRCLE_HINT := "Das Schiff landet nicht, sondern bleibt über der Landezone in der Luft. Der Trupp bleibt an Bord, bis du landen lässt."


## Known arrival mode or "" for an unknown value (commands reject "", stored state falls back).
static func normalize_arrival_mode(arrival_mode: String) -> String:
	var mode: String = arrival_mode.strip_edges().to_lower()
	return mode if ARRIVAL_MODES.has(mode) else ""


## Unknown or empty mode behaves as "land".
static func sanitize_arrival_mode(arrival_mode: String) -> String:
	var mode: String = normalize_arrival_mode(arrival_mode)
	return mode if not mode.is_empty() else DEFAULT_ARRIVAL_MODE


## Data of one path: {} for normal, an unknown path and a missing data block (= behaves like normal).
## rules: optional replacement of the whole data file (tests); default AD.definition().
static func path_rules(approach_path: String, rules: Dictionary = {}) -> Dictionary:
	var path: String = sanitize_path(approach_path)
	if path == PATH_NORMAL:
		return {}
	var source: Dictionary = rules if not rules.is_empty() else AD.definition()
	return Dictionary(Dictionary(Dictionary(source.get("approach_paths", {})).get("paths", {})).get(path, {}))


static func path_has_effect(approach_path: String, rules: Dictionary = {}) -> bool:
	return not path_rules(approach_path, rules).is_empty()


static func accident_rules(rules: Dictionary = {}) -> Dictionary:
	var source: Dictionary = rules if not rules.is_empty() else AD.definition()
	return Dictionary(Dictionary(source.get("approach_paths", {})).get("accident", {}))


## Accident chance of one approach: pmax x (1 - pilot)^2 (pmax from the data, 0 for normal).
static func accident_probability(approach_path: String, pilot_skill: float, rules: Dictionary = {}) -> float:
	var pmax: float = float(path_rules(approach_path, rules).get("accident_max", 0.0))
	var pilot: float = clampf(pilot_skill, 0.0, 1.0)
	return clampf(pmax * (1.0 - pilot) * (1.0 - pilot), 0.0, 1.0)


## One seeded accident roll per approach: same seed text, same result (a repeated order does not
## roll again). Two numbers are drawn every time (accident roll, hull loss roll), so the loss
## never depends on whether the accident happened. Hull loss is in percentage points.
static func accident_check(approach_path: String, pilot_skill: float, seed_text: String, rules: Dictionary = {}) -> Dictionary:
	var path: String = sanitize_path(approach_path)
	var probability: float = accident_probability(path, pilot_skill, rules)
	var result := {"path": path, "possible": probability > 0.0, "pilot_skill": clampf(pilot_skill, 0.0, 1.0), "probability": probability, "threshold": probability,
		"roll": -1.0, "occurred": false, "hull_loss": 0, "reason": ""}
	if probability <= 0.0:
		result["reason"] = "kein Unfallrisiko"
		return result
	var limits: Dictionary = accident_rules(rules)
	var loss_min: int = int(limits.get("hull_loss_min_percent", 20))
	var loss_max: int = maxi(int(limits.get("hull_loss_max_percent", 40)), loss_min)
	var rng := RandomNumberGenerator.new()
	rng.seed = AD.seed_to_int("%s:approach_path:%s" % [seed_text, path])
	var roll: float = rng.randf()
	var loss_roll: float = rng.randf()
	result["roll"] = roll
	result["occurred"] = roll < probability
	result["hull_loss"] = roundi(lerpf(float(loss_min), float(loss_max), loss_roll)) if bool(result.occurred) else 0
	result["reason"] = "Wurf %.3f %s Schwelle %.3f" % [roll, "unter" if bool(result.occurred) else "nicht unter", probability]
	return result


## The pilot value that belongs to the ship, by the craft's own craft_type (the craft card / aircraft
## definition carries "dropship" or "fighter"): a fighter reads fighter_piloting and, where that is
## unset (campaign pilots carry only dropship_piloting), the dropship_piloting the approach read before
## LA; every other craft reads dropship_piloting. skills: {"dropship_piloting": float, "fighter_piloting":
## float}; missing or negative values (unset) fall back to 0.5 like the approach always did.
static func pilot_skill_for_craft_type(craft_type: String, skills: Dictionary) -> float:
	var keys: Array = ["fighter_piloting", "dropship_piloting"] if craft_type.strip_edges().to_lower() == CRAFT_TYPE_FIGHTER else ["dropship_piloting"]
	for key in keys:
		var value: Variant = skills.get(key, -1.0)
		if typeof(value) in [TYPE_FLOAT, TYPE_INT] and float(value) >= 0.0:
			return clampf(float(value), 0.0, 1.0)
	return DEFAULT_PILOT_SKILL


## Steil: the time in the effective area is counted PER BATTERY, in the volleys where the ship is inside
## that battery's weapon range (not its radar or sight range, which is longer). Of those n volleys
## the ship keeps the last ceil(n x factor); in the earlier ones that battery has no track on it
## (it has to find the ship again, so it needs its warning and lock volleys anew). Fewer than three
## volleys in weapon range lose nothing: ceil(1 x f) = 1, ceil(2 x f) = 2 for f = 0.6.
## Returns {"stations": {id: {"in_range", "kept", "dropped": [volley indices]}}, "in_range", "kept", "factor"}
## (in_range / kept summed over the stations). No battery in weapon range: nothing to cut.
static func exposure_window(samples: Array, vehicles: Array, factor: float) -> Dictionary:
	var stations: Dictionary = {}
	var total: int = 0
	var kept_total: int = 0
	for vehicle in vehicles:
		var zone: Array = []
		for index in range(samples.size()):
			var cell: Vector2i = plane_to_cell(Vector2(samples[index]))
			if in_weapon_range(String(vehicle.unit_id), HEX.distance(Vector2i(vehicle.cell), cell)):
				zone.append(index)
		var in_range: int = zone.size()
		if in_range == 0:
			continue
		var kept: int = in_range if factor >= 1.0 else clampi(ceili(float(in_range) * maxf(factor, 0.0)), 1, in_range)
		stations[String(vehicle.instance_id)] = {"in_range": in_range, "kept": kept, "dropped": zone.slice(0, in_range - kept)}
		total += in_range
		kept_total += kept
	return {"stations": stations, "in_range": total, "kept": kept_total, "factor": factor}


## exposure_window -> build_volleys' silenced argument: {instance_id: {volley index: true}}.
static func silenced_volleys(window: Dictionary) -> Dictionary:
	var silenced: Dictionary = {}
	var stations: Dictionary = Dictionary(window.get("stations", {}))
	for instance_id in stations.keys():
		var indices: Dictionary = {}
		for index in Array(Dictionary(stations[instance_id]).get("dropped", [])):
			indices[int(index)] = true
		silenced[String(instance_id)] = indices
	return silenced


## Stations that had the ship inside their WEAPON range (min..max) at some volley but never a clear
## line to it there. "in_range" lists the stations that had it in weapon range at all.
static func station_cover(vehicles: Array, volleys: Array) -> Dictionary:
	var masked: Array = []
	var in_range: Array = []
	for vehicle in vehicles:
		var instance_id: String = String(vehicle.instance_id)
		var clear: int = 0
		var blocked: int = 0
		for volley in volleys:
			var contact: Dictionary = Dictionary(Dictionary(volley).get("contacts", {})).get(instance_id, {})
			if not bool(contact.get("in_weapon_range", false)):
				continue
			if bool(contact.get("has_line_of_sight", true)):
				clear += 1
			else:
				blocked += 1
		if clear + blocked > 0:
			in_range.append(instance_id)
		if blocked > 0 and clear == 0:
			masked.append(instance_id)
	return {"masked": masked, "in_range": in_range}


static func masked_stations(vehicles: Array, volleys: Array) -> Array:
	return Array(station_cover(vehicles, volleys).masked)


static func _percent_text(fraction: float) -> String:
	var percent: float = fraction * 100.0
	if absf(percent - roundf(percent)) < 0.05:
		return "%d" % roundi(percent)
	return ("%.1f" % percent).replace(".", ",")


## Hint text of one path button; every number comes from the data and the ship's pilot
## (pilot_skill < 0: no pilot figure).
static func path_tooltip(approach_path: String, pilot_skill: float = -1.0, rules: Dictionary = {}) -> String:
	var path: String = sanitize_path(approach_path)
	if path == PATH_NORMAL:
		return "Normale Flugbahn: wie bisher, kein zusätzliches Unfallrisiko."
	var data: Dictionary = path_rules(path, rules)
	var label: String = String(PATH_LABELS.get(path, path))
	if data.is_empty():
		return "%s: ohne Wirkung (keine Daten)." % label
	var parts: Array = []
	if data.has("exposure_factor"):
		parts.append("kürzer im Feuer (je Stellung nur %s %% der Zeit in deren Waffenreichweite). Hat eine Stellung nur ein oder zwei Feuergelegenheiten, bringt Steil nichts" % _percent_text(float(data.exposure_factor)))
	if bool(data.get("terrain_masking", false)):
		parts.append("Gelände kann die Flugabwehr verdecken")
	var text: String = "%s: %s." % [label, ", ".join(parts)] if not parts.is_empty() else "%s." % label
	var pmax: float = float(data.get("accident_max", 0.0))
	if pmax > 0.0:
		text += " Unfallrisiko %s %% mal Pilotenfaktor" % _percent_text(pmax)
		if pilot_skill >= 0.0:
			text += ", bei diesem Piloten %s %%" % _percent_text(accident_probability(path, pilot_skill, rules))
		text += "."
	return text


## Effective stats of the model's default loadout; hull from integrity (0..100).
static func ship_for(model_id: String, integrity: int, max_integrity: int = 100) -> Dictionary:
	var models: Dictionary = Dictionary(CATALOG.definition().get("models", {}))
	var model: String = model_id if models.has(model_id) else DEFAULT_MODEL
	var stats: Dictionary = CATALOG.effective_stats(model, CATALOG.default_loadout(model))
	if not bool(stats.get("ok", false)):
		return {"ok": false, "reason": "ship_stats_unavailable"}
	var initial: Dictionary = SYSTEMS.initial(stats, float(stats.get("hull_capacity", 100.0)))
	if not bool(initial.get("ok", false)):
		return {"ok": false, "reason": "ship_stats_unavailable"}
	var state: Dictionary = initial.state
	var fraction: float = clampf(float(integrity) / float(maxi(max_integrity, 1)), 0.01, 1.0)
	state.hull = float(state.hull_capacity) * fraction
	return {"ok": true, "model_id": model, "stats": stats, "state": state}


## The samples and volleys of one approach (before any dice): path, its data, the steil window per
## battery, the volley list the resolver gets. Same context as resolve(). Tests count the batteries'
## firing opportunities with it; resolve() uses it.
static func approach_volleys(context: Dictionary) -> Dictionary:
	var rules: Dictionary = Dictionary(context.get("rules", {}))
	var path: String = sanitize_path(String(context.get("approach_path", "")))
	var path_data: Dictionary = path_rules(path, rules)
	var height_at: Callable = context.get("height_at")
	var vehicles: Array = Array(context.get("vehicles", []))
	var start_plane: Vector2 = Vector2(context.get("start_plane", Vector2.ZERO))
	var lz_plane: Vector2 = Vector2(context.get("lz_plane", Vector2.ZERO))
	var step: float = sample_step_for(path_data, rules)
	var samples: Array = []
	# A4 Schritt 5: Tiefflug umfliegt Massive. Nur mit Datenschalter avoid_massifs UND uebergebener Einteilung (massif_layout); sonst wie bisher.
	var route: Dictionary = {}
	var ship_ground_at: Callable = Callable()
	var layout: Variant = context.get("massif_layout")
	if bool(path_data.get("avoid_massifs", false)) and layout != null:
		route = approach_route_for_layout(start_plane, lz_plane, layout, {"step": step, "max_detour_factor": float(path_data.get("max_detour_factor", DEFAULT_MAX_DETOUR_FACTOR))})
		samples = Array(route.samples)
		if int(route.lz_massif) >= 0:
			ship_ground_at = lifted_ground(height_at, layout, int(route.lz_massif), int(height_at.call(plane_to_cell(lz_plane))))
	else:
		samples = approach_samples(start_plane, lz_plane, step)
	var style: String = sanitize_style(String(context.get("approach_style", "")))
	var profile_id: String = String(path_data.get("profile", profile_for_style(style)))
	var window: Dictionary = {}
	if path_data.has("exposure_factor"):
		window = exposure_window(samples, vehicles, float(path_data.exposure_factor))
	var masking: bool = cover_enabled(path_data, rules)
	var volleys: Array = build_volleys(vehicles, samples, height_at, bool(context.get("crew_ready", false)), profile_id, masking, silenced_volleys(window), ship_ground_at)
	return {"path": path, "path_data": path_data, "vehicles": vehicles, "samples": samples, "style": style, "profile_id": profile_id, "masking": masking,
		"decision": decision_for_style(style), "window": window, "volleys": volleys, "route": route}


## context: vehicles, start_plane, lz_plane, height_at, crew_ready, pilot_skill,
## seed, model_id, integrity (0..100), approach_style, approach_path (LA; "" = normal),
## massif_layout (A4-5, optional: MassifLayout of the map; only with the path data avoid_massifs does the Tiefflug fly around massifs),
## rules (optional replacement of the data file, tests only).
## Path "normal" (or a missing approach_paths block) computes exactly as before LA.
static func resolve(context: Dictionary) -> Dictionary:
	var ship: Dictionary = ship_for(String(context.get("model_id", DEFAULT_MODEL)), int(context.get("integrity", 100)))
	if not bool(ship.get("ok", false)):
		return ship
	var rules: Dictionary = Dictionary(context.get("rules", {}))
	var approach: Dictionary = approach_volleys(context)
	var path: String = String(approach.path)
	var path_data: Dictionary = approach.path_data
	var vehicles: Array = approach.vehicles
	var samples: Array = approach.samples
	var style: String = String(approach.style)
	var profile_id: String = String(approach.profile_id)
	var decision: String = String(approach.decision)
	var window: Dictionary = approach.window
	var volleys: Array = approach.volleys
	var result: Dictionary = AD.resolve_approach({
		"seed": String(context.get("seed", "")), "pilot_skill": float(context.get("pilot_skill", 0.5)),
		"ship_model": String(ship.model_id), "ship_stats": ship.stats, "ship_state": ship.state, "decision": decision,
		"volleys": volleys, "approach_style": style,
	})
	var plan: Dictionary = summarize(result, String(context.get("seed", "")))
	plan["decision"] = decision
	plan["approach_style"] = style
	plan["approach_profile"] = profile_id
	plan["volley_count"] = samples.size()
	plan["approach_path"] = path
	if not Dictionary(approach.route).is_empty():
		# Nur Datenfeld fuer die Anzeige (label: "umflogen (+N Felder)" / "Massiv überflogen" / ""); der Controller zeigt es nicht von selbst.
		var route: Dictionary = approach.route
		plan["approach_route"] = {"mode": String(route.mode), "reason": String(route.reason), "label": String(route.label), "detour_fields": int(route.detour_fields), "over_lz_massif": bool(route.over_lz_massif)}
	if (not path_data.is_empty() or bool(approach.masking)) and bool(plan.get("ok", false)):
		_apply_path_effects(plan, path, path_data, vehicles, volleys, window, context, rules, bool(approach.masking))
	return plan


## LA: terrain cover report, steil window and the one accident roll, written into the plan
## (plan.path_report, a changed plan.message / outcome / hull_percent). Only for paths with data.
static func _apply_path_effects(plan: Dictionary, path: String, path_data: Dictionary, vehicles: Array, volleys: Array, window: Dictionary, context: Dictionary, rules: Dictionary, masking: bool = false) -> void:
	var report := {"path": path, "stations_total": vehicles.size(), "stations_in_range": [], "stations_masked": [], "window": {}}
	if not window.is_empty():
		var window_stations: Dictionary = {}
		for instance_id in Dictionary(window.stations).keys():
			window_stations[instance_id] = {"in_range": int(Dictionary(window.stations[instance_id]).in_range), "kept": int(Dictionary(window.stations[instance_id]).kept)}
		report["window"] = {"in_range": int(window.in_range), "kept": int(window.kept), "factor": float(window.factor), "stations": window_stations}
	var sentences: Array = []
	var flight_name: String = String(PATH_FLIGHT_NAMES.get(path, path))
	if masking or bool(path_data.get("terrain_masking", false)):
		var cover: Dictionary = station_cover(vehicles, volleys)
		var masked: Array = cover.masked
		report["stations_masked"] = masked
		report["stations_in_range"] = cover.in_range
		if not masked.is_empty():
			# N of the stations that would have had the ship in weapon range (not all stations on the map).
			sentences.append("%s: %d von %d Stellungen durch Gelände verdeckt." % [flight_name, masked.size(), Array(cover.in_range).size()])
	var accident: Dictionary = accident_check(path, float(context.get("pilot_skill", DEFAULT_PILOT_SKILL)), String(context.get("seed", "")), rules)
	if bool(accident.possible) and not bool(plan.get("landing_allowed", true)):
		# The air defence turned the approach away: it never reaches the ground, so nothing is rolled against it.
		accident["occurred"] = false
		accident["hull_loss"] = 0
		accident["skipped"] = "approach_aborted"
	if bool(accident.occurred):
		var floor_percent: int = hull_floor_percent(rules)
		var before: int = int(plan.hull_percent)
		plan["hull_percent"] = maxi(before - int(accident.hull_loss), floor_percent)
		accident["hull_loss_applied"] = before - int(plan.hull_percent)
		if String(plan.get("outcome", OUTCOME_NONE)) == OUTCOME_NONE:
			plan["outcome"] = OUTCOME_ACCIDENT
		if String(plan.get("message", "")).begins_with("Flugabwehr: "):
			# After flak hits the card names the hull once, AFTER the accident: the flak sentence loses its
			# own hull figure (it was the value before the accident).
			plan["message"] = "Flugabwehr: %d Treffer" % int(plan.get("hits", 0))
			sentences.append("Unfall im %s: Rumpf -%d %%, jetzt %d %%." % [flight_name, int(accident.hull_loss_applied), int(plan.hull_percent)])
		else:
			sentences.append("Unfall im %s: Rumpf -%d %%." % [flight_name, int(accident.hull_loss_applied)])
	report["accident"] = accident
	plan["path_report"] = report
	plan["accident_occurred"] = bool(accident.occurred)
	if not sentences.is_empty():
		var flak_text: String = String(plan.get("message", ""))
		plan["message"] = (flak_text + ". " if not flak_text.is_empty() else "") + " ".join(sentences)


static func hull_floor_percent(rules: Dictionary = {}) -> int:
	return maxi(int(accident_rules(rules).get("hull_floor_percent", 1)), 1)


## Landing outcome and German one-line message from a resolver result.
static func summarize(result: Dictionary, seed_text: String) -> Dictionary:
	if not bool(result.get("ok", false)):
		return {"ok": false, "reason": String(result.get("reason", "resolver_failed")), "engaged": false, "landing_allowed": true, "result": result}
	var plan: Dictionary = {"ok": true, "engaged": not Array(result.get("events", [])).is_empty(), "result": result,
		"event_id": "air_defense:" + seed_text, "landing_allowed": true, "outcome": OUTCOME_NONE, "message": "",
		"hits": int(result.get("hits", 0)), "hull_percent": roundi(float(result.get("hull_fraction", 1.0)) * 100.0)}
	if not bool(plan.engaged):
		return plan
	if bool(result.get("destroyed", false)):
		# No crashed-dropship path exists in the controller: forced break-off, hull floored at 1 %.
		plan.hull_percent = 1
		plan.outcome = OUTCOME_DESTROYED
		plan.landing_allowed = false
		plan.message = "Flugabwehr: Anflug abgebrochen, Schiff schwer getroffen, Rumpf 1 %"
	elif bool(result.get("broke_off", false)):
		plan.hull_percent = maxi(int(plan.hull_percent), 1)
		plan.outcome = OUTCOME_BROKE_OFF
		plan.landing_allowed = false
		plan.message = "Flugabwehr: Anflug abgebrochen, Rumpf %d %%" % int(plan.hull_percent)
	else:
		plan.hull_percent = maxi(int(plan.hull_percent), 1)
		plan.outcome = OUTCOME_PRESSED_ON
		plan.message = "Flugabwehr: %d Treffer, Rumpf %d %%" % [int(plan.hits), int(plan.hull_percent)]
	return plan


## Next AirAssetStatus snapshot of the craft: integrity := hull percent,
## state hit / damaged after damage, otherwise a visible warning.
static func status_snapshot_after(prior: Dictionary, craft_id: String, display_name: String, plan: Dictionary) -> Dictionary:
	var seed_status: Dictionary = prior.duplicate(true)
	if seed_status.is_empty():
		seed_status = {"asset_type": AIR_ASSET_STATUS.TYPE_DROPSHIP, "display_name": display_name, "state": AIR_ASSET_STATUS.STATE_INTACT, "integrity": 100, "max_integrity": 100}
	seed_status["asset_id"] = craft_id
	var status = AIR_ASSET_STATUS.from_dict(seed_status)
	var previous_integrity: int = int(status.integrity)
	var next_integrity: int = clampi(roundi(float(plan.get("hull_percent", 100)) * float(status.max_integrity) / 100.0), 1, int(status.max_integrity))
	status.apply_threat({"next_state": AIR_ASSET_STATUS.STATE_THREATENED, "warning_visible": true, "reason": "air_defense_" + String(plan.get("outcome", OUTCOME_NONE)),
		"event_id": String(plan.get("event_id", "")), "weapon_id": "", "attacker_unit_id": ""})
	if next_integrity < previous_integrity:
		status.apply_damage(previous_integrity - next_integrity)
	elif int(plan.get("hits", 0)) > 0:
		status.state = AIR_ASSET_STATUS.STATE_HIT
	status.metadata["air_defense"] = {"outcome": String(plan.get("outcome", "")), "hits": int(plan.get("hits", 0)),
		"hull_percent": int(plan.get("hull_percent", 100)), "event_id": String(plan.get("event_id", ""))}
	return Dictionary(status.to_snapshot()).duplicate(true)


## Status after a ground service repair: integrity full, state intact, warning off.
## Terminal states (destroyed / crashed) are not repaired here.
static func repaired_status_snapshot(prior: Dictionary, event_id: String = "") -> Dictionary:
	if prior.is_empty() or AIR_ASSET_STATUS.is_terminal_state(String(prior.get("state", ""))):
		return {}
	var status = AIR_ASSET_STATUS.from_dict(prior.duplicate(true))
	status.integrity = int(status.max_integrity)
	status.state = AIR_ASSET_STATUS.STATE_INTACT
	status.warning_visible = false
	status.locked_by_unit_id = ""
	status.threat_weapon_id = ""
	status.last_reason = "ground_service_repair"
	if not event_id.is_empty():
		status.last_event_id = event_id
	return Dictionary(status.to_snapshot()).duplicate(true)

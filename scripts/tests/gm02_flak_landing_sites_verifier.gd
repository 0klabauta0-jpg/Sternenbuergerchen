extends SceneTree
## L2 (docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md): static criteria of the two landing sites in reach of the
## flak "Hagel" on GM02 Relaisgrat. Reads only the map JSON and the pure air-defence helpers, no mission scene.
## 1. both sites carry the field-scale hull: the measured raster of all four approaches fits a plane box of
##    +-8.0 x +-7.8 around the landing cell; that box plus one ring is flat, free and walkable (exit + scatter).
## 2. both lie inside Hagel's weapon range.
## 3. line of sight for a low approach (terrain masking as path "tief" computes it): site 1 open, site 2 behind the crest.
## 4. both are reachable on foot from the west landing deck gm02_pad_alpha.
## 5. fixed seeds (dice, not a rule): a normal approach into site 2 lands from every direction; flying into site 1
##    over the battery (SE) is broken off. A normal approach has no terrain masking today.
const PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
const AD = preload("res://scripts/combat/air_defense_engagement.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const LOS = preload("res://scripts/core/los_system.gd")
const MAP_PATH := "res://maps/Ground_Mission02_128x128.json"
const HULL_HALF := Vector2(8.0, 7.8)
const OFFSETS := {"NW": Vector2(-180.0, -112.0), "NE": Vector2(180.0, -112.0), "SW": Vector2(-180.0, 112.0), "SE": Vector2(180.0, 112.0)}
const OFFMAP_DISTANCE := 3200.0 # DROP_OFFMAP_MAX_DISTANCE: GM02 is large enough for the clamp
var passed := 0
var failed := 0
var tiles := {}


func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	for t in Array(data.tiles):
		tiles[Vector2i(int(t.grid_position.x), int(t.grid_position.y))] = t
	var height_at := func(c: Vector2i) -> int: return int(Dictionary(tiles.get(c, {})).get("height_level", 0))
	var presentation: Dictionary = data.place_presentation
	var sites: Array = Array(presentation.get("air_defense_landing_sites", []))
	check(sites.size() == 2 and String(sites[0].id) == "gm02_hagel_offen" and String(sites[1].id) == "gm02_hagel_gedeckt", "the map names the two flak landing sites (offen, gedeckt)")
	var vehicles: Array = PLAN.vehicles_from_props(Array(presentation.props), height_at)
	var hagel: Dictionary = {}
	for vehicle in vehicles:
		if String(vehicle.unit_id) == "hagel": hagel = vehicle
	check(not hagel.is_empty() and vehicles.size() == 2, "Hagel and Donnerkeil stand on the map")
	if sites.size() != 2 or hagel.is_empty():
		_finish()
		return
	var reach: int = int(AD.unit("hagel").get("weapon_range_hex", 0))
	var start: Vector2i = HEX.round_axial(HEX.plane_to_axial(_pad_center(presentation, "gm02_pad_alpha")))
	var reachable: Dictionary = _walk(start)
	var masked_share := {}
	for site in sites:
		var cell := Vector2i(int(site.cell[0]), int(site.cell[1]))
		var level: int = int(site.level)
		var hull: Array = _site_cells(cell)
		var bad: Array = []
		for c in hull:
			var t: Dictionary = tiles.get(c, {})
			if t.is_empty() or int(t.height_level) != level or not bool(t.walkable) or int(t.get("ramp_direction", -1)) >= 0 or not String(t.get("object_type_id", "")).is_empty():
				bad.append(c)
		check(bad.is_empty() and hull.size() > 300, "%s: hull box plus ring (%d cells) is flat, free and walkable on level %d %s" % [site.id, hull.size(), level, str(bad.slice(0, 5))])
		var distance: int = HEX.distance(Vector2i(hagel.cell), cell)
		check(distance <= reach, "%s: %d cells from Hagel, inside its weapon range %d" % [site.id, distance, reach])
		check(reachable.has(cell), "%s: reachable on foot from the west deck gm02_pad_alpha" % site.id)
		var hidden := 0
		for c in hull:
			if not _sees(hagel, c, height_at):
				hidden += 1
		masked_share[site.id] = float(hidden) / float(hull.size())
		print("%s: cell %s level %d, Hagel distance %d, hidden from Hagel (low approach) %d / %d" % [site.id, str(cell), level, distance, hidden, hull.size()])
	var open_cell := Vector2i(int(sites[0].cell[0]), int(sites[0].cell[1]))
	var covered_cell := Vector2i(int(sites[1].cell[0]), int(sites[1].cell[1]))
	check(_sees(hagel, open_cell, height_at) and float(masked_share.gm02_hagel_offen) == 0.0, "site 1 lies open in front of Hagel: clear line to every hull cell")
	check(not _sees(hagel, covered_cell, height_at) and float(masked_share.gm02_hagel_gedeckt) >= 0.5, "site 2 lies behind terrain: the centre and %d %% of the hull are hidden from Hagel" % roundi(float(masked_share.gm02_hagel_gedeckt) * 100.0))
	# Fixed seeds as the mission controller rolls them (craft id + landing position): dice, documented as such.
	for craft in ["craft_a", "craft_b"]:
		var landed := []
		for angle in OFFSETS.keys():
			var plan: Dictionary = _resolve(vehicles, height_at, covered_cell, craft, angle, "normal")
			if bool(plan.landing_allowed):
				landed.append(angle)
		check(landed.size() == 4, "fixed seed %s: a normal approach into site 2 lands from every direction %s" % [craft, str(landed)])
	var hot: Dictionary = _resolve(vehicles, height_at, open_cell, "craft_a", "SE", "normal")
	print("site 1, SE over the battery, normal: ", hot.message)
	check(not bool(hot.landing_allowed) and String(hot.message).begins_with("Flugabwehr: Anflug abgebrochen"), "fixed seed craft_a: flying into site 1 over the battery (SE) is broken off: " + String(hot.message))
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


func _pad_center(presentation: Dictionary, id: String) -> Vector2:
	for pad in Array(presentation.get("pads", [])):
		if String(pad.id) == id:
			return Vector2(float(pad.center[0]), float(pad.center[1]))
	return Vector2.ZERO


func _site_cells(cell: Vector2i) -> Array:
	var center: Vector2 = HEX.axial_to_plane(Vector2(cell))
	var box := {}
	for dr in range(-12, 13):
		for dq in range(-20, 21):
			var c := cell + Vector2i(dq, dr)
			var p: Vector2 = HEX.axial_to_plane(Vector2(c))
			if absf(p.x - center.x) <= HULL_HALF.x + 0.000001 and absf(p.y - center.y) <= HULL_HALF.y + 0.000001:
				box[c] = true
	for c in box.keys():
		for d in HEX.DIRECTIONS:
			box[c + d] = true
	return box.keys()


## Low approach line of sight exactly as path "tief" computes it (mount above Hagel, ship at the low profile).
func _sees(hagel: Dictionary, cell: Vector2i, height_at: Callable) -> bool:
	var mount: float = float(int(hagel.ground_level) + AD.MOUNT_LEVELS)
	var delta: int = AD.height_delta_levels(int(height_at.call(cell)), "low", int(hagel.ground_level))
	var blocker: Vector2i = LOS.new().find_first_blocker_grid(Vector2i(hagel.cell), cell, PLAN._HeightReader.new(height_at), Vector2.INF, Vector2.INF, false, Vector2(mount, mount + float(delta)))
	return blocker == LOS.NO_BLOCKER_GRID


func _resolve(vehicles: Array, height_at: Callable, cell: Vector2i, craft: String, angle: String, style: String) -> Dictionary:
	var lz_plane: Vector2 = HEX.axial_to_plane(Vector2(cell))
	var lz_world := Vector2((lz_plane.x - lz_plane.y) * 64.0, (lz_plane.x + lz_plane.y) * 32.0)
	var d: Vector2 = Vector2(OFFSETS[angle]).normalized() * OFFMAP_DISTANCE
	var start_plane: Vector2 = lz_plane + Vector2((d.y / 32.0 + d.x / 64.0) * 0.5, (d.y / 32.0 - d.x / 64.0) * 0.5)
	return PLAN.resolve({"vehicles": vehicles, "height_at": height_at, "crew_ready": true, "start_plane": start_plane, "lz_plane": lz_plane,
		"pilot_skill": PLAN.DEFAULT_PILOT_SKILL, "seed": craft + str(lz_world) + ":air_defense", "integrity": 100, "model_id": "cutlass",
		"approach_style": style, "approach_path": "normal"})


## Walking: neighbours connect where both edge heights match (ramps rise by one level towards ramp_direction),
## the same rule tools/build_ground_mission02.py uses.
func _edge(t: Dictionary, from: Vector2i, to: Vector2i) -> float:
	var ramp: int = int(t.get("ramp_direction", -1))
	if ramp < 0:
		return float(t.height_level)
	var up: Vector2i = HEX.DIRECTIONS[ramp]
	var step: Vector2i = to - from
	return float(t.height_level) + (1.0 if step == up else 0.0 if step == -up else 0.5)


func _walk(start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d in HEX.DIRECTIONS:
			var nxt: Vector2i = cur + d
			if seen.has(nxt) or not tiles.has(nxt) or not bool(tiles[nxt].walkable):
				continue
			if absf(_edge(tiles[cur], cur, nxt) - _edge(tiles[nxt], nxt, cur)) < 0.000001:
				seen[nxt] = true
				queue.append(nxt)
	return seen

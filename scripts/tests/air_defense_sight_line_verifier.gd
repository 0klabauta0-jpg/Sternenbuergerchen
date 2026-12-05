extends SceneTree
## Task docs/tasks/FLUGABWEHR_DECKUNG_ANFLUG_2026_12_05.md: the static sight line from a battery's weapon mount to the
## approaching ship (map height levels only, no physics). Free line, covered line, edge (equal height = clear), a crest
## lower than the ship but above the line, and the configuration block terrain_cover.
const PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
const AD = preload("res://scripts/combat/air_defense_engagement.gd")
var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _init() -> void:
	# A straight row of cells along q; the crest sits on cell (5,0).
	var flat := func(_c: Vector2i) -> int: return 0
	var crest_at := func(level: int) -> Callable:
		return func(c: Vector2i) -> int: return level if c == Vector2i(5, 0) else 0
	var a := Vector2i(0, 0)
	var b := Vector2i(10, 0)
	check(PLAN.sight_line_clear(a, b, 1.0, 6.0, flat), "free line over flat ground")
	# Line from 1 to 6 over 10 fields: height 3.5 at the crest (t = 0.5).
	check(not PLAN.sight_line_clear(a, b, 1.0, 6.0, crest_at.call(4)), "crest 4 above the line (3.5): covered, although lower than the ship (6)")
	check(PLAN.sight_line_clear(a, b, 1.0, 6.0, crest_at.call(3)), "crest 3 below the line (3.5): clear")
	# Edge: line from 2 to 6 is exactly 4.0 at the crest.
	check(PLAN.sight_line_clear(a, b, 2.0, 6.0, crest_at.call(4)), "edge: crest exactly as high as the line (4 = 4) does not cover")
	check(not PLAN.sight_line_clear(a, b, 2.0, 6.0, crest_at.call(5)), "edge plus one level covers")
	# The end cells never cover (the battery's own cell, the cell under the ship).
	var ends := func(c: Vector2i) -> int: return 9 if c == a or c == b else 0
	check(PLAN.sight_line_clear(a, b, 1.0, 6.0, ends), "start and end cell never cover")
	check(PLAN.sight_line_clear(a, Vector2i(1, 0), 1.0, 6.0, crest_at.call(9)), "neighbour cells: nothing in between, clear")
	# Same result in both directions (the hex line is symmetric).
	check(PLAN.sight_line_clear(b, a, 6.0, 1.0, crest_at.call(3)) and not PLAN.sight_line_clear(b, a, 6.0, 1.0, crest_at.call(4)), "symmetric: the same crest covers from both ends")
	# Configuration.
	var cover: Dictionary = PLAN.cover_rules()
	check(bool(cover.get("enabled", false)), "data block terrain_cover is switched on for every approach path")
	check(is_equal_approx(PLAN.sample_step_for({}, {}), float(cover.get("sample_step_hex", -1.0))), "probe step comes from terrain_cover.sample_step_hex (%s)" % str(PLAN.sample_step_for({}, {})))
	check(AD.mount_levels() == int(cover.get("mount_levels", -1)), "mount height comes from terrain_cover.mount_levels (%d)" % AD.mount_levels())
	check(is_equal_approx(PLAN.sample_step_for({"sample_step_hex": 2.5}, {}), 2.5), "a path's own sample_step_hex wins")
	var off := {"terrain_cover": {"enabled": false}}
	check(not PLAN.cover_enabled({}, off) and PLAN.cover_enabled({"terrain_masking": true}, off) and PLAN.cover_enabled({}, {}), "cover switch: data block or the path's terrain_masking")
	# Volleys: a battery at (0,0) level 0, the ship approaches along q over a crest at (5,0); normal profile (6 levels).
	var vehicles := [{"instance_id": "hagel@0,0", "unit_id": "hagel", "cell": Vector2i(0, 0), "ground_level": 0}]
	var samples := [PLAN.axial_to_plane(Vector2(10, 0)), PLAN.axial_to_plane(Vector2(8, 0)), PLAN.axial_to_plane(Vector2(7, 0)), PLAN.axial_to_plane(Vector2(3, 0))]
	var volleys: Array = PLAN.build_volleys(vehicles, samples, crest_at.call(5), true, "normal", true)
	var seen: Array = []
	for volley in volleys:
		seen.append(bool(Dictionary(Dictionary(volley.contacts)["hagel@0,0"]).has_line_of_sight))
	print("volleys behind a crest of 5 (mount 1, ship 6): ", seen)
	check(seen == [false, false, false, true], "volleys: behind the crest the ship is hidden, in front of it seen %s" % str(seen))
	var open: Array = PLAN.build_volleys(vehicles, samples, crest_at.call(5), true, "normal", false)
	check(bool(Dictionary(Dictionary(open[0].contacts)["hagel@0,0"]).has_line_of_sight), "without cover the same volley sees the ship")
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

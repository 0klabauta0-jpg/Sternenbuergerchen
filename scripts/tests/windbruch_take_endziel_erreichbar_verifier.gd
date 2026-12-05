extends SceneTree
## Windbruch (docs/tasks/WINDBRUCH_TAKE_ENDZIEL_2026_12_05.md): Erreichbarkeit des Nehmen-Endziels direkt auf der echten Karte
## maps/windbruch_outpost.json, ohne Einsatzsimulation. Echte SimulationRoot mit Hex-Bewegung, echter MovementController.
## Truppfuehrer steht am Sammelpunkt wie in campaign_five_actual_sorties (80 % von der Deckmitte zur Wache).
## Im Einsatz war das Endziel (29,33) unerreichbar; auf der nackten Karte ist es erreichbar (Ursache ist Laufzeitzustand des
## Einsatzes, nicht das Gelaende). Der Pruefer nimmt deshalb das begehbare, aber vom Sammelpunkt abgeschnittene Feld, das am
## naechsten an (29,33) liegt, als Nehmen-Endziel.
## Kriterien: (1) das Endziel wird als unerreichbar erkannt, (2) der reparierte Platz ist laut Wegsuche erreichbar und wird
## wirklich erlaufen, (3) er liegt hoechstens MAX_CELLS Felder vom alten Ziel, (4) die Wache liegt von dort in Gefechtsreichweite.
const SIM = preload("res://scripts/core/simulation_root.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const ACTOR = preload("res://scripts/npc/test_unit.gd")
const MOVEMENT = preload("res://scripts/tactical/fireteam_movement_controller.gd")
const CONNECTIVITY = preload("res://scripts/terrain/terrain_connectivity.gd")
const MAP_PATH := "res://maps/windbruch_outpost.json"
const DECK := Vector2(-1658, 2845)
const OLD_GOAL := Vector2i(29, 33)
const MAX_CELLS := 3
const SEARCH_CELLS := 8
const REPAIR_MSEC_MAX := 100
## Gefechtsbereich aus campaign_five_actual_sorties ("actual squad reaches outpost combat area").
const COMBAT_RANGE := 640.0

var _passed := 0
var _failed := 0

func _init() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("WINDBRUCH_TAKE_TIMEOUT")
		quit(2))
	call_deferred("_run")

func _check(ok: bool, text: String) -> bool:
	if ok: _passed += 1
	else: _failed += 1
	print("PASS: " if ok else "FAIL: ", text)
	return ok

func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 and _passed > 0 else 1)

func _run() -> void:
	var map = MAP.load_from_file(MAP_PATH)
	if not _check(map != null and not map.has_load_issue(), "Windbruch-Karte laedt"):
		_finish(); return
	var scene := Node.new()
	root.add_child(scene)
	var terrain = REGISTRY.new()
	scene.add_child(terrain)
	var size: Dictionary = map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in Array(map.get_tiles()):
		terrain.register_tile(tile)
	terrain.prepare_spatial_queries()
	var units = UNITS.new()
	scene.add_child(units)
	var sim = SIM.new()
	scene.add_child(sim)
	sim.unit_registry_path = sim.get_path_to(units)
	sim.terrain_registry_path = sim.get_path_to(terrain)
	sim.set_physics_process(false)
	if not _check(bool(sim.configure_hex_ground_runtime(map, terrain).get("ok", false)), "Hex-Bewegung auf der Windbruch-Karte eingerichtet"):
		_finish(); return
	var guard: Vector2 = map.get_marker_position("spawn_enemy_defense")
	var start_grid: Vector2i = terrain.resolve_walkable_target(DECK.lerp(guard, 0.80)).get("replacement_grid", Vector2i.ZERO)
	var actor := ACTOR.new()
	actor.unit_id = "campaign_leader"
	actor.team_id = "team_alpha"
	actor.fireteam_id = "ft1"
	actor.is_fireteam_lead = true
	scene.add_child(actor)
	actor.set_physics_process(false)
	units.register_unit(actor.unit_id, actor)
	sim.register_known_unit(actor.unit_id, actor)
	var admitted: Dictionary = sim.admit_hex_ground_actor_group(PackedStringArray([actor.unit_id]), start_grid)
	if not _check(bool(admitted.get("ok", false)), "Truppfuehrer steht am Sammelpunkt %s (%s)" % [str(start_grid), str(admitted.get("reason", ""))]):
		_finish(); return
	var link = CONNECTIVITY.for_registry(terrain)
	print("INFO (29,33) auf der nackten Karte vom Sammelpunkt verbunden: ", link.connected(OLD_GOAL, start_grid))
	var goal_grid := Vector2i(999999, 999999)
	for dq in range(-SEARCH_CELLS, SEARCH_CELLS + 1):
		for dr in range(-SEARCH_CELLS, SEARCH_CELLS + 1):
			var cell := OLD_GOAL + Vector2i(dq, dr)
			if HEX.distance(cell, OLD_GOAL) > SEARCH_CELLS or not terrain.is_walkable(cell) or link.connected(cell, start_grid) != 0:
				continue
			if goal_grid.x == 999999 or HEX.distance(cell, OLD_GOAL) < HEX.distance(goal_grid, OLD_GOAL):
				goal_grid = cell
	if not _check(goal_grid.x != 999999, "Begehbares, abgeschnittenes Feld nahe (29,33) gefunden (%s)" % str(goal_grid)):
		_finish(); return
	var old_goal: Vector2 = terrain.grid_to_world(goal_grid)
	print("INFO Wache %s Feld %s, altes Ziel %s, Abstand Ziel-Wache %.0f" % [str(guard), str(terrain.world_to_grid(guard)), str(old_goal), old_goal.distance_to(guard)])
	var movement = MOVEMENT.new()
	var started: Dictionary = movement.start_execution("ft1", "take", 0, old_goal, null, [actor], actor, sim, terrain)
	_check(bool(started.get("started", false)), "Nehmen auf das abgeschnittene Feld startet")
	var state: Dictionary = movement._execution_by_fireteam["ft1"]
	state.final_target_position = old_goal
	state.current_anchor_target_position = old_goal
	state.current_target_positions[actor.unit_id] = old_goal
	movement._reissue_current_stage(state, movement._build_member_records([actor], actor), sim, terrain)
	var before: Dictionary = {}
	for tick in range(1200):
		sim._physics_process(0.1)
		before = sim.get_hex_movement_readout(actor.unit_id)
		if before.get("status") in ["blocked", "arrived"]: break
	print("INFO Readout zum alten Ziel: ", before, " steht auf ", sim.get_hex_unit_state(actor.unit_id).get("grid"))
	_check(before.get("reason") == "unreachable_target", "(1) Endziel wird als unerreichbar erkannt (%s/%s)" % [str(before.get("status")), str(before.get("reason"))])
	var t0 := Time.get_ticks_msec()
	var repaired = movement._repair_unreachable_take_goal(state, sim, terrain, actor.unit_id, old_goal)
	var repair_ms := Time.get_ticks_msec() - t0
	if not _check(repaired is Vector2, "Endziel bekommt einen Ausweichplatz"):
		_finish(); return
	# Laeuft im Spieltakt: die begrenzte Suche darf keinen Ruckler erzeugen.
	_check(repair_ms <= REPAIR_MSEC_MAX, "Suche nach dem Ausweichplatz bleibt unter %d ms (%d ms)" % [REPAIR_MSEC_MAX, repair_ms])
	var repaired_grid: Vector2i = terrain.world_to_grid(repaired)
	var cells: int = HEX.distance(repaired_grid, goal_grid)
	print("INFO Ausweichplatz %s, %d Felder vom alten Ziel" % [str(repaired_grid), cells])
	var plan: Dictionary = sim.plan_hex_ground_actor_approach(PackedStringArray([actor.unit_id]), repaired, 32.0)
	_check(bool(plan.get("ok", false)), "(2) Ausweichplatz ist laut Wegsuche erreichbar (%s)" % str(plan.get("reason", "")))
	_check(cells <= MAX_CELLS, "(3) Ausweichplatz liegt hoechstens %d Felder vom alten Ziel (%d)" % [MAX_CELLS, cells])
	_check(Vector2(repaired).distance_to(guard) <= COMBAT_RANGE, "(4) Wache liegt vom Ausweichplatz in Gefechtsreichweite (%.0f <= %.0f)" % [Vector2(repaired).distance_to(guard), COMBAT_RANGE])
	state.erase("unreachable_take_attempts")
	var finished := false
	for round in range(80):
		if bool(movement.update_execution("ft1", [actor], actor, sim, terrain).get("finished", false)):
			finished = true
			break
		for tick in range(20): sim._physics_process(0.1)
	var at: Vector2i = sim.get_hex_unit_state(actor.unit_id).get("grid", Vector2i(-9999, -9999))
	_check(finished and at == repaired_grid, "(2) Truppfuehrer erlaeuft den Ausweichplatz und Nehmen schliesst ab (steht auf %s)" % str(at))
	_finish()

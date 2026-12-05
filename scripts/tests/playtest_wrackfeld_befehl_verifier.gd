extends "res://scripts/tests/playtest_bedienfaelle_landing_base.gd"
## Playtest 01.12.2026, Vorrang 1 (Fall 2 in docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md):
## "Ein Trupp haengt nach einem Bewegungsbefehl auf das Satelliten-/Wrackfeld fest."
## Echter Kampagnenweg bis zur Landung auf satellite_crash_site (wie mission_dropship_reland_probe), Trupp steht draussen.
## Dann wie der Spieler: Rechtsklick-Bewegungsbefehl direkt auf ein gesperrtes Feld im Wrackfeld, GO.
## Pruefungen (Akzeptanz aus dem Playtest):
##  A) Das Zielfeld liegt wirklich im Wrackfeld (nicht begehbar, Objekt).
##  B) Der Trupp bewegt sich nach dem Befehl tatsaechlich auf das Wrack zu und kommt am erreichbaren Rand zur Ruhe
##     (kein Mitglied bleibt dauerhaft "blocked"/"waiting" ohne Fortschritt).
##  C) Ein Folgebefehl auf ein freies Feld neben dem Datenmarker wird angenommen und der Trupp erreicht es.
##  D) Danach ist "Satellitendaten sichern" bedienbar (vom erreichbaren Nachbarfeld).
##  E/F) Nahbereich: Bewegen (E) und Nehmen (F) direkt auf ein Wrackfeld zwei Felder neben dem Marker; der Trupp kommt
##     zur Ruhe und ein Folgebefehl bewegt ihn wieder.
## Schreibt Kampagnenstaende nur in ein Wegwerfprofil (review2_isolated_user_guard).
## Schlusszeile: WRACKFELD_BEFEHL passed=N failed=M

## Gesperrtes Feld im Wrackfeld relativ zum Datenmarker (siehe Kartenauszug in der Task-Datei).
const WRECK_OFFSET := Vector2i(-4, 6)
## Wrackfeld zwei Felder neben dem Marker (Nahbereich) und Versatz des Folgeziels, damit der Folgebefehl eine echte Bewegung ist.
const NEAR_WRECK_OFFSET := Vector2i(-2, 1)
const BACK_OFFSET := Vector2i(3, -2)
## Ruhe = keine Ortsaenderung eines Mitglieds ueber diese Spielzeit (Sekunden).
const SETTLE_GAME_SECONDS := 12.0
const WALK_TIMEOUT_MSEC := 150000

func _members(controller: Node) -> Array[String]:
	var ids: Array[String] = []
	for id: String in _crew_ids:
		if id == _pilot_id: continue
		ids.append(id)
	return ids

func _grids(simulation: Node, ids: Array[String]) -> Dictionary:
	var out := {}
	for id in ids:
		var state: Dictionary = simulation.call("get_hex_unit_state", id)
		out[id] = state.get("grid", Vector2i(999999, 999999))
	return out

func _readouts(simulation: Node, ids: Array[String]) -> Dictionary:
	var out := {}
	for id in ids:
		var r: Dictionary = simulation.call("get_hex_movement_readout", id)
		out[id] = "%s/%s goal=%s" % [str(r.get("status", "")), str(r.get("reason", "")), str(r.get("goal_grid", ""))]
	return out

func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	var d := a - b
	return int((absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2)

## Wartet, bis alle Mitglieder SETTLE_GAME_SECONDS lang stillstehen; gibt die Endlagen zurueck.
func _wait_settled(simulation: Node, ids: Array[String], label: String) -> Dictionary:
	var deadline: int = Time.get_ticks_msec() + WALK_TIMEOUT_MSEC
	var last: Dictionary = _grids(simulation, ids)
	var still_since: int = int(simulation.call("get_tick"))
	var tick_rate: float = float(Engine.physics_ticks_per_second)
	var start_grids: Dictionary = last.duplicate()
	var moved_any := false
	while Time.get_ticks_msec() < deadline:
		await physics_frame
		var now: Dictionary = _grids(simulation, ids)
		if now != last:
			last = now
			still_since = int(simulation.call("get_tick"))
			moved_any = moved_any or now != start_grids
		elif float(int(simulation.call("get_tick")) - still_since) / tick_rate >= SETTLE_GAME_SECONDS:
			return {"settled": true, "moved": moved_any, "grids": now}
	print("SETTLE_TIMEOUT ", label, " ", last, " ", _readouts(simulation, ids))
	return {"settled": false, "moved": moved_any, "grids": last}

func _run() -> void:
	if not await _prepare_campaign():
		await _end(); return
	if not _check(await _launch_and_land("satellite_recovery", MAP_PATH), "Echte Landung, Trupp steht draussen"): await _end(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	var terrain: Node = simulation.call("get_hex_ground_terrain_registry")
	var map = MAP.load_from_file(MAP_PATH)
	var ids: Array[String] = _members(controller)
	var marker_world: Vector2 = map.get_marker_position("satellite_data")
	var marker_grid: Vector2i = terrain.world_to_grid(marker_world)
	var wreck_grid: Vector2i = marker_grid + WRECK_OFFSET
	var wreck_world: Vector2 = terrain.grid_to_world(wreck_grid)
	# A) Zielfeld ist Wrackfeld
	_check(not bool(terrain.call("is_walkable", wreck_grid)), "A: Befehlsziel %s liegt im gesperrten Wrackfeld" % str(wreck_grid))
	var start: Dictionary = _grids(simulation, ids)
	print("WRECK start=", start, " marker=", marker_grid, " wreck=", wreck_grid)

	# B) Bewegungsbefehl direkt auf das Wrack + GO
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	var ordered: bool = controller.call("issue_right_click_command_for_test", wreck_world, "move", false)
	_check(ordered, "B: Rechtsklick-Bewegungsbefehl auf das Wrackfeld wird angenommen")
	var go: bool = controller.call("execute_selected_fireteam_orders")
	_check(go, "B: GO fuer den Wrackbefehl wird angenommen (%s)" % str(controller.get("_last_command_text")))
	var first: Dictionary = await _wait_settled(simulation, ids, "wrack")
	var grids: Dictionary = first.grids
	var near := 0
	for id in ids:
		if _hex_distance(Vector2i(grids[id]), wreck_grid) <= 12: near += 1
	print("WRECK after=", grids, " readouts=", _readouts(simulation, ids), " plans=", str(controller.call("_serialize_order_plans")).substr(0, 600))
	_check(bool(first.moved) and near == ids.size(), "B: Trupp laeuft zum Wrack und kommt am erreichbaren Rand an (%d von %d hoechstens 12 Felder vom Ziel, bewegt %s)" % [near, ids.size(), str(first.moved)])

	# C) Folgebefehl auf freies Feld neben dem Datenmarker
	var free_grid: Vector2i = marker_grid
	for next: Vector2i in terrain.get_legal_hex_neighbors(marker_grid):
		if bool(terrain.call("is_walkable", next)) and next.x > marker_grid.x:
			free_grid = next
			break
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	var follow: bool = controller.call("issue_right_click_command_for_test", terrain.grid_to_world(free_grid), "move", false)
	var follow_go: bool = controller.call("execute_selected_fireteam_orders")
	_check(follow and follow_go, "C: Folgebefehl auf freies Feld %s angenommen (GO %s, %s)" % [str(free_grid), str(follow_go), str(controller.get("_last_command_text"))])
	var second: Dictionary = await _wait_settled(simulation, ids, "folge")
	var arrived := 0
	for id in ids:
		if _hex_distance(Vector2i(second.grids[id]), free_grid) <= 3: arrived += 1
	print("FOLLOW after=", second.grids, " readouts=", _readouts(simulation, ids))
	_check(arrived == ids.size(), "C: Trupp erreicht nach dem Folgebefehl das freie Feld (%d von %d hoechstens 3 Felder entfernt)" % [arrived, ids.size()])

	# D) Daten vom Nachbarfeld bedienbar
	var usable := false
	for entry: Dictionary in Array(controller.call("get_mission_interaction_runtime_use_state_snapshot").get("interactions", [])):
		if String(entry.get("interaction_id", "")) == "satellite_data":
			usable = String(entry.get("runtime_use_status", "")) == "usable"
			print("USE satellite_data ", entry.get("runtime_use_status", ""), " ", entry.get("blocked_reason", ""))
	_check(usable, "D: 'Satellitendaten sichern' ist vom erreichbaren Nachbarfeld bedienbar")

	# E/F) Nahbereich: vom Feld neben dem Marker erst Bewegen, dann Nehmen direkt auf ein Wrackfeld zwei Felder neben dem
	# Marker; nach jedem Befehl muss ein Folgebefehl zurueck auf das freie Feld noch greifen.
	var near_wreck: Vector2i = marker_grid + NEAR_WRECK_OFFSET
	_check(not bool(terrain.call("is_walkable", near_wreck)), "E: Nahziel %s liegt im gesperrten Wrackfeld" % str(near_wreck))
	for command_type: String in ["move", "take"]:
		var tag := "E" if command_type == "move" else "F"
		controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
		var accepted: bool = controller.call("issue_right_click_command_for_test", terrain.grid_to_world(near_wreck), command_type, false)
		var started: bool = controller.call("execute_selected_fireteam_orders")
		_check(accepted and started, "%s: %s-Befehl auf das nahe Wrackfeld angenommen (%s)" % [tag, command_type, str(controller.get("_last_command_text"))])
		var settled: Dictionary = await _wait_settled(simulation, ids, tag + "_wrack")
		print(tag, " after=", settled.grids, " readouts=", _readouts(simulation, ids))
		_check(bool(settled.settled), "%s: Trupp kommt nach dem %s-Befehl auf das Wrack zur Ruhe (kein Dauerlauf)" % [tag, command_type])
		controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
		var back_ok: bool = controller.call("issue_right_click_command_for_test", terrain.grid_to_world(free_grid + BACK_OFFSET), "move", false)
		var back_go: bool = controller.call("execute_selected_fireteam_orders")
		var back: Dictionary = await _wait_settled(simulation, ids, tag + "_folge")
		var back_near := 0
		for id in ids:
			if _hex_distance(Vector2i(back.grids[id]), free_grid + BACK_OFFSET) <= 3: back_near += 1
		print(tag, " folge=", back.grids, " readouts=", _readouts(simulation, ids))
		_check(back_ok and back_go and back_near == ids.size(), "%s: Folgebefehl nach dem %s-Befehl bewegt den Trupp wieder (%d von %d am Ziel, %s)" % [tag, command_type, back_near, ids.size(), str(controller.get("_last_command_text"))])
	await _end()

func _end() -> void:
	print("WRACKFELD_BEFEHL passed=%d failed=%d" % [_passed, _failed])
	await _finish()

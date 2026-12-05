extends SceneTree
## A2/A3 (docs/tasks/A2_A3_AUFSITZEN_ZIELSCHIFF_2026_12_05.md): Aufsitzen am angeklickten Schiff, Liegende sperren die anderen nicht.
## Fixture-Controller (wie polisa_regular_visit_pilot_guard_verifier): die Ortsfragen (Schiff gelandet, Zugang, Hoehenstufe) sind
## gestellt, die Entscheidung (Schnappschuss, Anforderung, Transportzustand) laeuft im echten Controller-Code.
## Ausgabe: PASS:/FAIL:, Schlusszeile "=== RESULTS: N passed, M failed ===".

class UnitFixture extends Node2D:
	var uid: String = ""
	var team: String = ""
	var vital: String = "fit"
	func get_unit_id() -> String: return uid
	func get_fireteam_id() -> String: return team
	func get_health() -> int: return 100 if vital == "fit" else 0
	func get_vital_state() -> String: return vital

class ControllerFixture extends "res://scripts/tests/mission_tactical_sandbox_controller.gd":
	var units: Array = []
	var crew_by_craft: Dictionary = {}
	var access_by_craft: Dictionary = {}
	var plateau_ids: Array = []
	var rules_on: bool = false
	var clicked_craft: String = ""
	var waypoint_targets: Array = []
	var feedback: Dictionary = {}
	func _can_issue_local_commands() -> bool: return true
	func _is_parked_campaign_dropship(craft_id: String) -> bool: return access_by_craft.has(craft_id)
	func get_campaign_ground_ship_access(craft_id: String) -> Dictionary:
		return {"ok": true, "position": access_by_craft[craft_id], "grid": Vector2i(1, 1)} if access_by_craft.has(craft_id) else {"ok": false}
	func _get_campaign_sortie_units() -> Array: return units
	func _campaign_craft_crew_ids(craft_id: String) -> PackedStringArray: return PackedStringArray(crew_by_craft.get(craft_id, []))
	func _campaign_casualty_rules_active() -> bool: return rules_on
	func _campaign_level_mismatch_text(_access: Dictionary, list: Array) -> String:
		for unit in list:
			if plateau_ids.has(String(unit.call("get_unit_id"))): return "Trupp steht auf einem Plateau"
		return ""
	func get_campaign_pilot_flight_guard(_craft_id: String, _all: bool = true) -> Dictionary: return {"ok": true}
	func _create_waypoints_for_selected_fireteams(world_position: Vector2, _replace: bool = false, _snap: bool = true, _refresh: bool = true) -> Array:
		waypoint_targets.append(world_position)
		return [world_position]
	func execute_selected_fireteam_orders() -> bool: return true
	func _update_ui(_heavy: bool = true, _force: bool = true) -> void: pass
	func _get_available_fireteam_ids() -> PackedStringArray: return PackedStringArray(["ft1", "ft2"])
	func _set_selected_fireteams(next: PackedStringArray, _emit: bool = true) -> void: _selected_fireteam_ids = next
	func _set_mission_dropship_card_feedback(craft_id: String, text: String) -> void: feedback[craft_id] = text
	func _landed_craft_id_at_screen_position(_screen: Vector2) -> String: return clicked_craft

var _passed := 0
var _failed := 0

func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: " + text)
	else:
		_failed += 1
		print("FAIL: " + text)

func _unit(uid: String, team: String, vital: String = "fit") -> UnitFixture:
	var unit := UnitFixture.new()
	unit.uid = uid
	unit.team = team
	unit.vital = vital
	return unit

func _build() -> Dictionary:
	var mission := Node.new()
	mission.set_meta("singleplayer_mission_identity", {"craft_id": "ship_a"})
	var controller := ControllerFixture.new()
	mission.add_child(controller)
	root.add_child(mission)
	for unit in [_unit("a1", "ft1"), _unit("a2", "ft1"), _unit("a3", "ft1"), _unit("b1", "ft2"), _unit("b2", "ft2")]:
		mission.add_child(unit)
		controller.units.append(unit)
	controller.crew_by_craft = {"ship_a": ["a1", "a2", "a3"], "ship_b": ["b1", "b2"]}
	controller.access_by_craft = {"ship_a": Vector2(100, 100), "ship_b": Vector2(900, 900)}
	return {"mission": mission, "controller": controller}

func _unit_of(controller: ControllerFixture, uid: String) -> UnitFixture:
	for unit in controller.units:
		if unit.uid == uid: return unit
	return null

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_scene_a2()
	_scene_a3()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func _scene_a2() -> void:
	var built := _build()
	var controller: ControllerFixture = built.controller
	# Vorgabe ohne Schiffs-ID: das Schiff des Einsatzes (ein Schiff), unveraendert.
	controller._selected_fireteam_ids = PackedStringArray(["ft1"])
	var plain: Dictionary = controller.get_selected_team_boarding_snapshot()
	_check(bool(plain.get("can_board", false)) and String(plain.get("craft_id", "")) == "ship_a", "A2 Standard ohne Argument: Trupp 1 kann am Einsatzschiff aufsitzen (%s)" % str(plain))
	# Trupp 2 gehoert zu Schiff B; Klick auf Kachel B.
	controller._selected_fireteam_ids = PackedStringArray(["ft2"])
	var snap_b: Dictionary = controller.get_selected_team_boarding_snapshot("ship_b")
	_check(bool(snap_b.get("can_board", false)) and String(snap_b.get("craft_id", "")) == "ship_b", "A2 Schnappschuss mit Schiff B: kann aufsitzen, Ziel ist B (%s)" % str(snap_b))
	var snap_a: Dictionary = controller.get_selected_team_boarding_snapshot("ship_a")
	_check(not bool(snap_a.get("can_board", true)) and String(snap_a.get("message", "")) == "Trupp gehört nicht zu diesem Schiff", "A2 Trupp 2 am falschen Schiff A: gehoert nicht dazu (%s)" % str(snap_a.get("message", "")))
	controller._selected_fireteam_ids = PackedStringArray()
	controller._ship_request_board("ship_b")
	var request: Dictionary = controller._transport_state.get_team_boarding("ft2")
	_check(String(request.get("craft_id", "")) == "ship_b", "A2 Kachel Aufnehmen an B: Trupp 2 geht zu B (%s)" % str(request))
	_check(controller.waypoint_targets.size() == 1 and controller.waypoint_targets[0] == Vector2(900, 900), "A2 Kachel an B: Weg fuehrt zum Zugang von B (%s)" % str(controller.waypoint_targets))
	_check(controller.feedback.has("ship_b") and not controller.feedback.has("ship_a"), "A2 Rueckmeldung steht an Schiff B (%s)" % str(controller.feedback))
	# Rechtsklick auf B mit gewaehltem Trupp 2.
	controller._transport_state.end_team_boarding("ft2")
	controller.waypoint_targets.clear()
	controller._selected_fireteam_ids = PackedStringArray(["ft2"])
	controller.clicked_craft = "ship_b"
	var handled: bool = controller._try_board_by_right_click_on_ship(Vector2.ZERO)
	var right: Dictionary = controller._transport_state.get_team_boarding("ft2")
	_check(handled and String(right.get("craft_id", "")) == "ship_b", "A2 Rechtsklick auf B: Trupp 2 geht zu B (%s)" % str(right))
	# Ein Schiff bleibt wie bisher: Kachel an A mit Trupp 1.
	controller._transport_state.end_team_boarding("ft2")
	controller._selected_fireteam_ids = PackedStringArray()
	controller.feedback.clear()
	controller._ship_prev_fireteam_ids = PackedStringArray(["ft1"])
	controller._ship_request_board("ship_a")
	var first: Dictionary = controller._transport_state.get_team_boarding("ft1")
	_check(String(first.get("craft_id", "")) == "ship_a" and controller.feedback.has("ship_a"), "A2 Kachel an A: Trupp 1 geht zu A, Rueckmeldung an A (%s)" % str(first))
	# Der HUD-Knopf ruft ohne Argument auf.
	controller._transport_state.end_team_boarding("ft1")
	controller._selected_fireteam_ids = PackedStringArray(["ft1"])
	var button: Dictionary = controller.request_selected_team_boarding()
	_check(bool(button.get("ok", false)) and String(controller._transport_state.get_team_boarding("ft1").get("craft_id", "")) == "ship_a", "A2 HUD-Knopf ohne Argument: wie bisher (%s)" % str(button))
	built.mission.free()

func _scene_a3() -> void:
	# Liegender auf abgetrenntem Plateau, zwei Einsatzfaehige am Schiff: frei und gelingt.
	var built := _build()
	var controller: ControllerFixture = built.controller
	controller.rules_on = true
	controller.plateau_ids = ["a1"]
	_unit_of(controller, "a1").vital = "down"
	controller._selected_fireteam_ids = PackedStringArray(["ft1"])
	var snap: Dictionary = controller.get_selected_team_boarding_snapshot()
	_check(bool(snap.get("can_board", false)), "A3 Liegender auf Plateau, Ausfallregeln an: Aufsitzen ist frei (%s)" % str(snap.get("message", "")))
	var answer: Dictionary = controller.request_selected_team_boarding()
	_check(bool(answer.get("ok", false)) and controller._transport_state.get_team_boarding("ft1").has("craft_id"), "A3 Anforderung gelingt, Trupp geht zum Schiff (%s)" % str(answer))
	built.mission.free()
	# Ohne Ausfallregeln bleibt die Hoehenmeldung.
	built = _build()
	controller = built.controller
	controller.rules_on = false
	controller.plateau_ids = ["a1"]
	controller._selected_fireteam_ids = PackedStringArray(["ft1"])
	snap = controller.get_selected_team_boarding_snapshot()
	_check(not bool(snap.get("can_board", true)) and String(snap.get("message", "")) == "Trupp steht auf einem Plateau", "A3 ohne Ausfallregeln: Hoehenmeldung bleibt (%s)" % str(snap.get("message", "")))
	answer = controller.request_selected_team_boarding()
	_check(not bool(answer.get("ok", true)), "A3 ohne Ausfallregeln: Anforderung abgelehnt (%s)" % str(answer))
	built.mission.free()
	# Regeln an, aber ein Einsatzfaehiger steht auf dem Plateau: Meldung bleibt.
	built = _build()
	controller = built.controller
	controller.rules_on = true
	controller.plateau_ids = ["a2"]
	_unit_of(controller, "a1").vital = "down"
	controller._selected_fireteam_ids = PackedStringArray(["ft1"])
	snap = controller.get_selected_team_boarding_snapshot()
	_check(not bool(snap.get("can_board", true)) and String(snap.get("message", "")) == "Trupp steht auf einem Plateau", "A3 Einsatzfaehiger auf Plateau: Hoehenmeldung bleibt (%s)" % str(snap.get("message", "")))
	built.mission.free()

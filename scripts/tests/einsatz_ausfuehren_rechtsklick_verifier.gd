extends "res://scripts/tests/campaign_five_actual_sorties_verifier.gd"
## A3 (docs/tasks/SPIELFEHLER_EINSATZ_2026_12_05.md): Nach einem zweiten Rechtsklick war „Ausführen (G)“ grau, ohne Meldung.
## Nachgestellt im echten Kampagnenauftrag 1: Trifft der Rechtsklick das gelandete Schiff, sitzt der Trupp auf (bestehende Regel,
## A2/A3 Aufsitzen). Der Trupp ist dann nicht mehr am Boden, „Ausführen“ ist zu Recht gesperrt. Geprüft wird, dass der Spieler
## das erfährt: Rückmeldezeile des Einsatz-HUD und Tooltip von „Ausführen“, auch nach weiteren Rechtsklicks und nach G.
## Rechtsklicks laufen über den Mausweg des Controllers (_begin/_finish_right_order_context_interaction).
## Eigener Benutzerordner empfohlen (APPDATA auf einen leeren Ordner), weil parallele Läufe den Kampagnenstand sperren.
## Ausgabe: PASS:/FAIL:, Schlusszeile "=== RESULTS: N passed, M failed ===".

const FEEDBACK_PATH := "../TacticalUI/A5TargetOrderPanel/Contents/Feedback"

func _go(controller: Node) -> Button:
	return controller.get_node("../TacticalUI").find_child("GoCommandMatrixButton", true, false) as Button

func _hud_feedback(controller: Node) -> String:
	controller.call("_refresh_button_state")
	controller.call("_update_ui")
	var label := controller.get_node_or_null(FEEDBACK_PATH) as Label
	return label.text if label != null else "<keine Rueckmeldezeile>"

func _right_click(controller: Node, screen: Vector2) -> void:
	controller.call("_begin_right_order_context_interaction", screen, false)
	controller.call("_finish_right_order_context_interaction", screen, false)
	for i in 3:
		await process_frame

func _finish() -> void:
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func _run() -> void:
	Engine.time_scale = 4.0
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	var initial: Dictionary = _screen.call("get_operations_snapshot")
	_pilot_id = String(Dictionary(initial.get("selected_craft", {})).get("pilot_id", ""))
	if not await _prepare_initial_base(): await _finish(); return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(operations.fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag 1 annehmen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel Absturzstelle")
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	for i in 30: await physics_frame
	var bridge = controller.get("_primary_view_bridge")
	var to_screen := func(world: Vector2) -> Vector2:
		return Vector2(bridge.call("world_to_screen_position", mission, controller.get_viewport(), world))
	var units: Array = controller.call("_get_fireteam_units", _team_id, false)
	var center := Vector2.ZERO
	for unit in units: center += (unit as Node2D).global_position
	center /= maxf(1.0, float(units.size()))
	var data: Vector2 = MAP.load_from_file("res://maps/satellite_crash_site.json").get_marker_position("satellite_data")
	var ship: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	# Erster Rechtsklick ins Gelände: Wegpunkt, Ausführen frei.
	await _right_click(controller, to_screen.call(center.lerp(data, 0.3)))
	controller.call("_refresh_button_state")
	_check(not _go(controller).disabled, "Erster Rechtsklick ins Gelände: Ausführen ist frei")
	# Zweiter Rechtsklick trifft das gelandete Schiff: Aufsitzen (bestehende Regel).
	await _right_click(controller, to_screen.call(ship))
	for i in 10: await physics_frame
	var aboard := not bool(controller.call("_is_fireteam_runtime_active", _team_id))
	_check(aboard, "Zweiter Rechtsklick auf das Schiff: Trupp sitzt auf (nicht mehr am Boden)")
	controller.call("_refresh_button_state")
	_check(_go(controller).disabled, "Trupp an Bord: Ausführen ist gesperrt")
	var feedback := _hud_feedback(controller)
	_check(not feedback.strip_edges().is_empty(), "Trupp an Bord: Rückmeldezeile nennt den Grund („%s“)" % feedback)
	_check(_go(controller).tooltip_text.contains("Absetzen"), "Tooltip von Ausführen nennt den Ausweg „Absetzen“ (%s)" % _go(controller).tooltip_text)
	# Weitere Rechtsklicks ins Gelände: Meldung statt stillem „WAYPOINT SET“.
	await _right_click(controller, to_screen.call(center.lerp(data, 0.6)))
	feedback = _hud_feedback(controller)
	_check(feedback == "Trupp muss zuerst aussteigen", "Weiterer Rechtsklick bei Trupp an Bord: Meldung „Trupp muss zuerst aussteigen“ („%s“)" % feedback)
	_check(_go(controller).disabled, "Weiterer Rechtsklick: Ausführen bleibt gesperrt")
	# Taste G (derselbe Aufruf wie die Taste): abgelehnt, mit Meldung.
	_check(not bool(controller.call("execute_selected_fireteam_orders")), "G bei Trupp an Bord wird abgelehnt")
	feedback = _hud_feedback(controller)
	_check(feedback == "Trupp muss zuerst aussteigen", "G bei Trupp an Bord: Meldung „Trupp muss zuerst aussteigen“ („%s“)" % feedback)
	await _finish()

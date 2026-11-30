extends "res://scripts/tests/pilot_aboard_save_20261128_verifier.gd"
## Reviewfix S2, 30.11.2026: Die Entscheidung "Pilot steigt mit aus" ueberlebt Speichern im Einsatz und Fortsetzen.
## Echte Erstlandung (Pilot bleibt an Bord, Trupp draussen), dann wird "Pilot steigt mit aus" gewaehlt. Speichern ueber den Menuepfad, Szene neu erzeugen,
## Fortsetzen: die Entscheidung gilt weiter, der Pilot ist aber weiter an Bord (Position != Entscheidung). Zweiter vollstaendiger Speicher-/Ladezyklus.
## Danach loest die naechste Absetzung den Pilot-Ausstieg aus (statt "nur der Pilot an Bord"); die Absetzfolge enthaelt genau die gespeicherte Person.
## Schlusszeile: PILOT_CHOICE_CONTINUE passed=N failed=M

func _capture_when_stable() -> Dictionary:
	var capture = load("res://scripts/mission/campaign_active_mission_capture.gd")
	var captured: Dictionary = capture.capture_components(_flow, _runtime)
	var deadline := Time.get_ticks_msec() + 30000
	while not captured.get("ok", false) and Time.get_ticks_msec() < deadline and String(captured.get("reason", "")) in ["checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup", "mission_lifecycle_busy", "mission_movement_pending", "transport_transition_pending"]:
		await create_timer(0.1).timeout
		captured = capture.capture_components(_flow, _runtime)
	return captured

# Speichern ueber den normalen Menuepfad, Szene verwerfen, ueber Continue neu aufbauen. Gibt den neuen TacticalController zurueck (oder null).
func _save_and_continue(label: String) -> Node:
	var captured: Dictionary = await _capture_when_stable()
	if not _check(captured.get("ok", false), "%s: Erfassen klappt (%s)" % [label, str(captured.get("reason", ""))]): return null
	var menu: Node = root.get_node("GlobalEscapeMenu")
	var saved: Dictionary = menu.call("save_current_mission_slot")
	if not _check(saved.get("ok", false), "%s: Speichern ueber das Menue (%s)" % [label, str(saved)]): return null
	_flow.queue_free()
	await process_frame
	START.request_start(self, "campaign", "continue")
	_flow = FLOW.instantiate(); root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _wait(func(): return bool(_flow.get_meta("campaign_active_restore_complete", false)) or _flow.has_meta("campaign_active_restore_error"), 60000, "%s: Wiederherstellung kommt zu einer Entscheidung" % label): return null
	if not _check(bool(_flow.get_meta("campaign_active_restore_complete", false)) and is_instance_valid(_flow.get("_active_mission")), "%s: Einsatz wird wiederhergestellt" % label):
		print("RESTORE_FAILURE ", _flow.get_meta("campaign_active_restore_error", {}))
		return null
	return _flow.get("_active_mission").get_node("TacticalController")

func _run() -> void:
	if OS.get_environment("POLISA_TEST_PROFILE").is_empty():
		printerr("isolated test profile required")
		quit(1)
		return
	Engine.time_scale = 4.0
	_configure_entry()
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate(); root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _end(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag angenommen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel gewaehlt")
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _end(); return
	var controller: Node = _flow.get("_active_mission").get_node("TacticalController")
	# Ausgangslage: Standard, Pilot an Bord, Trupp draussen.
	_check(bool(controller.call("_is_pilot_kept_aboard", _craft_id, _pilot_id)) and not bool(controller.call("_is_pilot_disembark_selected", _craft_id)), "Ausgangslage: Standardvorgabe, der Pilot bleibt an Bord")
	_check(not controller.get("_deployed_unit_ids").has(_pilot_id) and controller.get("_embarked_unit_ids").has(_pilot_id), "Ausgangslage: Pilot an Bord, nicht abgesetzt")
	# Entscheidung "Pilot steigt mit aus" waehlen (Position bleibt: noch an Bord).
	var toggled: Dictionary = controller.call("request_campaign_pilot_disembark_toggle", _craft_id)
	_check(bool(toggled.get("ok", false)) and bool(toggled.get("pilot_disembarks", false)) and bool(controller.call("_is_pilot_disembark_selected", _craft_id)), "Vor dem Speichern: Pilot steigt mit aus gewaehlt")
	_check(controller.get("_embarked_unit_ids").has(_pilot_id) and not controller.get("_deployed_unit_ids").has(_pilot_id), "Vor dem Speichern: die Wahl bewegt den Piloten nicht (weiter an Bord)")
	# Erster Speicher-/Ladezyklus.
	var rc: Node = await _save_and_continue("Zyklus 1")
	if rc == null: await _end(); return
	_check_choice_survived(rc, "Zyklus 1")
	# Zweiter vollstaendiger Zyklus: der erneute Export traegt die Entscheidung weiter.
	rc = await _save_and_continue("Zyklus 2")
	if rc == null: await _end(); return
	_check_choice_survived(rc, "Zyklus 2")
	# Der Trupp steht nach dem Fortsetzen noch auf den Ausstiegsfeldern (vorhandenes Verhalten: "Ausstieg wartet auf freie Felder").
	# Der Truppfuehrer geht ueber den normalen Bewegungsbefehl ein Stueck vom Schiff weg, damit der Pilot ein freies Feld findet.
	var simulation: Node = _flow.get("_active_mission").get_node("SimulationRoot")
	var leader_id := ""
	for id: String in _crew_ids:
		if id != _pilot_id: leader_id = id
	var leader: Node2D = rc.call("_get_campaign_sortie_unit", leader_id)
	var ship_position: Vector2 = rc.call("_campaign_landed_craft_position", _craft_id)
	var away: Vector2 = (leader.global_position - ship_position).normalized()
	if away.length() < 0.5: away = Vector2.RIGHT
	var leader_start: Vector2 = leader.global_position
	simulation.enqueue_command({"type": "move_to_position", "unit_id": leader_id, "team_id": "team_alpha", "target_position": leader_start + away * 320.0, "command_token": "s2_leader_clear", "move_speed_factor": 1.0, "source_command_type": "s2_probe"})
	_check(await _wait(func(): return leader.global_position.distance_to(leader_start) > 120.0, 20000, "Truppfuehrer raeumt das Ausstiegsfeld"), "Truppfuehrer hat das Ausstiegsfeld geraeumt")
	# Naechste Absetzung: statt "only_pilot_aboard" laeuft der Pilot-Ausstieg als Abfolge, mit der gespeicherten Person.
	var out: Dictionary = rc.call("request_campaign_crew_deployment", _craft_id)
	_check(bool(out.get("ok", false)) and String(out.get("reason", "")) != "only_pilot_aboard", "Nach dem Fortsetzen: Absetzen wird angenommen (%s)" % str(out))
	var sequence_ids: Array = []
	for unit in Array(rc.get("_drop_sequence_units")):
		if unit != null and unit.has_method("get_unit_id"): sequence_ids.append(String(unit.call("get_unit_id")))
	_check(String(rc.get("_drop_sequence_phase")) == "unloading" and sequence_ids == [_pilot_id], "Nach dem Fortsetzen: die Absetzfolge enthaelt genau den gespeicherten Piloten (%s, %s)" % [str(rc.get("_drop_sequence_phase")), str(sequence_ids)])
	# Der Pilot steigt tatsaechlich aus, sobald ein Ausstiegsfeld frei ist (der Trupp steht evtl. noch auf den Feldern).
	var pilot_out: bool = await _wait(func(): return rc.get("_deployed_unit_ids").has(_pilot_id) and not rc.get("_embarked_unit_ids").has(_pilot_id), 20000, "Nach dem Fortsetzen: der Pilot steigt aus")
	if not pilot_out:
		print("PILOT_OUT_STATE phase=", rc.get("_drop_sequence_phase"), " text=", rc.get("_last_command_text"), " embarked=", rc.get("_embarked_unit_ids"), " deployed=", rc.get("_deployed_unit_ids").keys())
	await _end()

func _check_choice_survived(rc: Node, label: String) -> void:
	_check(bool(rc.call("_is_pilot_disembark_selected", _craft_id)) and not bool(rc.call("_is_pilot_kept_aboard", _craft_id, _pilot_id)), "%s: die Entscheidung \"Pilot steigt mit aus\" gilt weiter" % label)
	# Position != Entscheidung: der Pilot steht weiter an Bord, der Trupp draussen.
	_check(not rc.get("_deployed_unit_ids").has(_pilot_id) and rc.get("_embarked_unit_ids").has(_pilot_id), "%s: der Pilot ist (noch) an Bord, nicht abgesetzt" % label)
	var pilot: Node = rc.call("_get_campaign_sortie_unit", _pilot_id)
	_check(pilot != null and bool(pilot.get_meta("dropship_embarked", false)) and not pilot.visible, "%s: der Pilot ist eingeschifft und unsichtbar" % label)
	var outside := 0
	for id: String in _crew_ids:
		if id != _pilot_id and rc.get("_deployed_unit_ids").has(id): outside += 1
	_check(outside == _crew_ids.size() - 1 and outside > 0, "%s: der Trupp steht draussen (%d)" % [label, outside])
	var occ: Dictionary = rc.call("get_campaign_craft_occupancy", _craft_id)
	_check(int(occ.get("pilot_aboard", -1)) == 1, "%s: Belegung zeigt Pilot 1 an Bord (%s)" % [label, str(occ)])

func _end() -> void:
	print("PILOT_CHOICE_CONTINUE passed=%d failed=%d" % [_passed, _failed])
	await _finish()

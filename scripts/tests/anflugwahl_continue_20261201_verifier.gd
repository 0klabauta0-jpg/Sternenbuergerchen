extends "res://scripts/tests/mca_r2c_approach_continue_probe.gd"
## Regression (docs/tasks/MISSIONSSCHIFF_KARTEN_ARBEITSKOPIE_2026_12_01.md, Schritt A): Die im Einsatz gewaehlte Anflugwahl
## (Stil, Anflugart, Ankunft) uebersteht Menue-Speichern und Datei-Continue, in der Karte, in der Arbeitskopie und im Flow-Planungsstand,
## und der naechste Absetzstart uebernimmt sie. Die Karte zeigt waehrenddessen den Winkel des laufenden Flugs.
## Dazu: Ein Stand ohne die Werte (aelterer Spielstand) laedt mit dem Standard.
## Echter Speicherpfad wie pilot_choice_continue_20261130_verifier / mca_r2c_approach_continue_probe.
## Schlusszeile: ANFLUGWAHL_CONTINUE passed=N failed=M


func _finish() -> void:
	print("ANFLUGWAHL_CONTINUE passed=%d failed=%d" % [_passed, _failed])
	await super._finish()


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
	if not await _prepare_initial_base(): await _probe_end(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag angenommen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel gewaehlt")
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _probe_end(); return
	var controller: Node = _flow.get("_active_mission").get_node("TacticalController")
	controller.call("_on_mission_dropship_card_approach_pressed", _craft_id, WANT.approach_angle)
	controller.call("_on_mission_dropship_card_approach_style_pressed", _craft_id, WANT.approach_style)
	controller.call("_on_mission_dropship_card_approach_path_pressed", _craft_id, WANT.approach_path)
	controller.call("_on_mission_dropship_card_arrival_mode_pressed", _craft_id, WANT.arrival_mode)
	var chosen: Dictionary = _snapshot(controller, "vor_Speichern")
	var chosen_effective: String = String(controller.call("_effective_arrival_mode"))
	_check(chosen.card_style == WANT.approach_style and chosen.card_path == WANT.approach_path and chosen.card_arrival == WANT.arrival_mode, "Vor dem Speichern traegt die Karte Stil/Art/Ankunft")
	var rc: Node = await _save_and_continue("Zyklus 1")
	if rc == null: await _probe_end(); return
	var after: Dictionary = _snapshot(rc, "nach_Continue")
	_flow_state("nach_Continue")
	_check(after.card_style == WANT.approach_style, "Karte: Stil nach Continue (%s)" % str(after.card_style))
	_check(after.card_path == WANT.approach_path, "Karte: Anflugart nach Continue (%s)" % str(after.card_path))
	_check(after.card_arrival == WANT.arrival_mode, "Karte: Ankunft nach Continue (%s)" % str(after.card_arrival))
	_check(after.field_style == WANT.approach_style and after.field_path == WANT.approach_path and after.field_arrival == WANT.arrival_mode, "Arbeitskopie nach Continue = Karte")
	_check(after.card_angle == chosen.card_angle, "Winkel der Karte unveraendert (%s -> %s)" % [str(chosen.card_angle), str(after.card_angle)])
	_check(String(Dictionary(rc.call("get_planning_state")).get("approach_angle", "")) == WANT.approach_angle, "Folgeflugwinkel bleibt nach Continue erhalten")
	var ps: Dictionary = Dictionary(_flow.get("_mission_planning_state"))
	_check(String(ps.get("approach_style", "")) == WANT.approach_style and String(ps.get("approach_path", "")) == WANT.approach_path and String(ps.get("arrival_mode", "")) == WANT.arrival_mode, "Flow-Planungsstand nach Continue traegt die Wahl")
	# Zurueckschreiben darf die Wahl nicht mehr ueberschreiben.
	rc.call("_select_mission_dropship_craft", _craft_id, false)
	rc.call("get_planning_state")
	var after_write: Dictionary = _snapshot(rc, "nach_Auswahl_und_Planungsstand")
	_check(after_write.card_style == WANT.approach_style and after_write.card_path == WANT.approach_path and after_write.card_arrival == WANT.arrival_mode, "Wahl uebersteht Auswahl und get_planning_state")
	# Naechster Absetzstart: dieselbe effektive Ankunft wie vor dem Speichern, Winkel aus der Karte.
	_check(String(rc.call("_effective_arrival_mode")) == chosen_effective, "Effektive Ankunft nach Continue = vor dem Speichern (%s)" % chosen_effective)
	rc.call("_prepare_drop_sequence_context")
	var dseq: RefCounted = rc.get("_drop_seq")
	_check(String(dseq.get("arrival_mode")) == chosen_effective, "Absetzstart uebernimmt die Ankunft (%s)" % str(dseq.get("arrival_mode")))
	_check(String(dseq.get("approach_angle")) == WANT.approach_angle, "Absetzstart uebernimmt den gewaehlten Folgeflugwinkel (%s)" % str(dseq.get("approach_angle")))
	print("ANFLUGWAHL_CONTINUE Kreisen_angeboten=%s effektiv=%s" % [str(rc.call("_can_arrive_circling")), chosen_effective])
	rc.call("_clear_drop_sequence_context", true)
	# Aelterer Stand: Karte ohne Anflugwerte -> Standard.
	# Gespeicherte Karte (nicht der Lesepfad, der die Arbeitskopie darueberlegt).
	for stored in Array(rc.get("_mission_drop_cards")):
		if stored is Dictionary and String(stored.get("craft_id", "")) == _craft_id:
			for key in ["approach_angle", "approach_style", "approach_path", "arrival_mode", "next_approach_angle"]:
				stored.erase(key)
	rc.call("_load_approach_choice_from_selected_card")
	var legacy: Dictionary = _snapshot(rc, "Altstand_ohne_Werte")
	_check(legacy.field_index == 0 and legacy.field_style == "normal" and legacy.field_path == "normal" and legacy.field_arrival == "land", "Altstand ohne Werte laedt mit dem Standard")
	await _probe_end()

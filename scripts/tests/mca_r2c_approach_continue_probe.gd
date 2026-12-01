extends "res://scripts/tests/pilot_choice_continue_20261130_verifier.gd"
## Probe R2c (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_R2C_2026_12_01.md): Bleibt die Anflugwahl (Winkel, Stil, Art, Ankunft) eines Schiffs
## nach Menue-Speichern und Datei-Continue erhalten, auch nachdem eine Aktion zurueckgeschrieben hat?
## Echter Speicherpfad wie pilot_choice_continue_20261130_verifier. Gesetzt wird ueber dieselben Karten-Handler wie in der Oberflaeche
## (_on_mission_dropship_card_approach_*_pressed). Gelesen wird die Karte (_find_mission_dropship_card_entry) und, nur zur Diagnose,
## die Einzelfelder _current_approach_* / _current_arrival_mode.
## Schlusszeile: MCA_R2C_PROBE ...  (kein Pass/Fail-Urteil ausser PROBE_RESULT=...)

const WANT := {"approach_angle": "SE", "approach_style": "aggressiv", "approach_path": "tief", "arrival_mode": "circle"}


func _snapshot(controller: Node, label: String) -> Dictionary:
	var card: Dictionary = Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id))
	var snap := {
		"card_angle": card.get("approach_angle", "<fehlt>"),
		"card_style": card.get("approach_style", "<fehlt>"),
		"card_path": card.get("approach_path", "<fehlt>"),
		"card_arrival": card.get("arrival_mode", "<fehlt>"),
		"field_index": controller.get("_current_approach_index"),
		"field_style": controller.get("_current_approach_style"),
		"field_path": controller.get("_current_approach_path"),
		"field_arrival": controller.get("_current_arrival_mode"),
		"selected": controller.get("_mission_drop_craft_id"),
	}
	print("MCA_R2C_PROBE %s %s" % [label, JSON.stringify(snap)])
	return snap


func _matches_card(s: Dictionary) -> bool:
	return s.card_angle == WANT.approach_angle and s.card_style == WANT.approach_style and s.card_path == WANT.approach_path and s.card_arrival == WANT.arrival_mode


## Diagnose: Kartenwerte im Transportblock (Wire) des Controllers.
func _wire_card(controller: Node, label: String) -> void:
	var exported: Dictionary = controller.call("export_transport_checkpoint")
	if not exported.has("value"):
		print("MCA_R2C_PROBE %s export_fehlt %s" % [label, str(exported.get("reason", ""))])
		return
	var data: Dictionary = Dictionary(load("res://scripts/mission/checkpoint_value_codec.gd").decode_value(exported.value).value)
	var out: Array = []
	for card in Array(Dictionary(data.get("fields", {})).get("_mission_drop_cards", [])):
		var d: Dictionary = Dictionary(card)
		out.append({"craft": d.get("craft_id", ""), "angle": d.get("approach_angle", "<fehlt>"), "style": d.get("approach_style", "<fehlt>"), "path": d.get("approach_path", "<fehlt>"), "arrival": d.get("arrival_mode", "<fehlt>")})
	print("MCA_R2C_PROBE %s wire_cards=%s" % [label, JSON.stringify(out)])


func _flow_state(label: String) -> void:
	var ps: Dictionary = Dictionary(_flow.get("_mission_planning_state"))
	print("MCA_R2C_PROBE %s flow_planning style=%s path=%s arrival=%s angle=%s full_plan_apply_count=%s" % [label, str(ps.get("approach_style", "<fehlt>")), str(ps.get("approach_path", "<fehlt>")), str(ps.get("arrival_mode", "<fehlt>")), str(ps.get("approach_angle", "<fehlt>")), str(_flow.get("_full_plan_apply_count"))])


func _probe_end() -> void:
	await _finish()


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
	var start: Dictionary = _snapshot(controller, "0_nach_Landung")
	# Wahl ueber die Karten-Handler setzen (wie die Oberflaeche).
	controller.call("_on_mission_dropship_card_approach_pressed", _craft_id, WANT.approach_angle)
	controller.call("_on_mission_dropship_card_approach_style_pressed", _craft_id, WANT.approach_style)
	controller.call("_on_mission_dropship_card_approach_path_pressed", _craft_id, WANT.approach_path)
	controller.call("_on_mission_dropship_card_arrival_mode_pressed", _craft_id, WANT.arrival_mode)
	var chosen: Dictionary = _snapshot(controller, "1_nach_Wahl_vor_Speichern")
	_check(_matches_card(chosen), "Vor dem Speichern traegt die Karte die Wahl (%s)" % JSON.stringify(chosen))
	_wire_card(controller, "1w_Export_vor_Speichern")
	_flow_state("1f_vor_Speichern")
	var rc: Node = await _save_and_continue("Zyklus 1")
	if rc == null: await _probe_end(); return
	var after_continue: Dictionary = _snapshot(rc, "2_a_nach_Continue")
	_wire_card(rc, "2w_Export_direkt_nach_Continue")
	_flow_state("2f_nach_Continue")
	# (b) Harmlose Aktionen, die zurueckschreiben: gleiche Schiffsauswahl, dann gleicher Anflugwinkel erneut.
	rc.call("_select_mission_dropship_craft", _craft_id, false)
	var after_select: Dictionary = _snapshot(rc, "3_b1_nach_Auswahl_gleiches_Schiff")
	rc.call("_on_mission_dropship_card_approach_pressed", _craft_id, "SE")
	var after_write: Dictionary = _snapshot(rc, "4_b2_nach_Zurueckschreiben_(Winkel_SE_erneut)")
	var result := "UNBEKANNT"
	if _matches_card(after_continue) and _matches_card(after_write):
		result = "WIDERLEGT"
	elif _matches_card(after_continue) and not _matches_card(after_write):
		result = "BESTAETIGT_ZURUECKSCHREIBEN_UEBERSCHREIBT"
	elif not _matches_card(after_continue):
		result = "BESTAETIGT_KARTE_NACH_CONTINUE_VERLOREN"
	var fields_default: bool = after_continue.field_style == "normal" and after_continue.field_path == "normal" and after_continue.field_arrival == "land"
	print("MCA_R2C_PROBE vorher=%s nachher_continue=%s nach_zurueckschreiben=%s Einzelfelder_nach_Continue_default=%s" % [JSON.stringify(chosen), JSON.stringify(after_continue), JSON.stringify(after_write), str(fields_default)])
	print("MCA_R2C_PROBE PROBE_RESULT=%s" % result)
	await _probe_end()

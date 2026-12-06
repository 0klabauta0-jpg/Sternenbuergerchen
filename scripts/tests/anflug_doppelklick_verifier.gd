extends "res://scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd"
## Absturz nach "Anflug starten" (Spielrunde 06.12.2026, 0xc0000005): Sternkarte -> Sprung in den Orbit des Satelliten ->
## Orbitdurchflug mit Automatik -> "Anflug starten" auf der echten Sternkarte, nach der Automatik noch einmal (Doppelklick).
## Der Orbitdurchflug ist kopflos sonst aus (meta_layer_flow: nur mit Bildschirm); dieser Pruefer schaltet ihn wie
## campaign_active_mission_continue_verifier ueber die Umgebungsvariablen ein.
## Variante ueber ANFLUG_VARIANT: "pending" (Vorgabe: erster Klick waehrend der Automatik, Doppelklick danach),
## "arrived" (kein Klick waehrend der Automatik; Doppelklick nach der Ankunft am Planetentor).
## Abschluss: === RESULTS: N passed, M failed ===

var _variant := "pending"
var _clicks: Array[String] = []
var _clicker_done := false


func _init() -> void:
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ONLY", "1")
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ORBIT", "1")
	var env_variant := OS.get_environment("ANFLUG_VARIANT")
	if env_variant in ["pending", "arrived"]: _variant = env_variant
	super._init()


func _run() -> void:
	_configure_entry()
	print("ANFLUG_DOPPELKLICK_BEGIN variant=", _variant, " display=", DisplayServer.get_name())
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if not _check(_runtime != null and bool(_runtime.get("_surface_orbit_path_enabled")), "Orbitdurchflug ist eingeschaltet (wie im Spiel mit Bildschirm)"):
		await _finish_probe(); return
	if not await _prepare_initial_base(): await _finish_probe(); return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = Dictionary(operations.get("selected_craft", {}))
	_craft_id = String(craft.get("id", "")); _pilot_id = String(craft.get("pilot_id", ""))
	var payload_teams: Array = Array(craft.get("payload_fireteam_ids", []))
	if not _check(not _craft_id.is_empty() and not payload_teams.is_empty(), "Schiff und Trupp vorhanden"):
		await _finish_probe(); return
	_team_id = String(payload_teams[0])
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if String(team.id) == _team_id:
			for member: Dictionary in Array(team.get("members", [])): _crew_ids.append(String(member.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery", "request_id": "dk:accept"}).get("ok", false), "Auftrag annehmen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery", "request_id": "dk:select"}).get("ok", false), "Absturzstelle waehlen")
	var landed: bool = await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json")
	_check(landed, "Einsatz geladen und Trupp abgesetzt (ohne Absturz)")
	await _wait(func(): return _clicker_done, 20000, "Klickfolge abgeschlossen")
	print("ANFLUG_DOPPELKLICK_CLICKS ", str(_clicks))
	_check(is_instance_valid(_flow.get("_active_mission")), "Genau eine Einsatzszene bleibt bestehen")
	_check(_count_missions() == 1, "Kein zweiter Einsatz durch den Doppelklick (%d)" % _count_missions())
	for i in 60: await process_frame
	await _finish_probe()


func _count_missions() -> int:
	return root.find_children("TacticalController", "", true, false).size()


func _star_map_button() -> Button:
	_flow.call("_show_star_map")
	var star_map: Node = _flow.get("_star_map_screen")
	return star_map.find_child("BeginApproach", true, false) as Button if star_map != null else null


func _click(label: String) -> void:
	var button := _star_map_button()
	if button == null:
		_clicks.append(label + ":kein_knopf"); return
	var star_map: Node = _flow.get("_star_map_screen")
	button.pressed.emit()
	var error: Label = star_map.get("_error") as Label
	_clicks.append("%s:phase=%s,transit=%s,fehler=%s" % [label, String(_space().get("phase", "")), String(Dictionary(_space().get("orbit_transit", {})).get("status", "-")), error.text if error != null else "-"])


func _transit_status() -> String:
	return String(Dictionary(_space().get("orbit_transit", {})).get("status", ""))


## Ersetzt den Anflug des Elternablaufs durch Klicks auf den echten Knopf der Sternkarte (Automatik eingestellt).
func _begin_orbit_approach(scenario_id: String, destination: String) -> Dictionary:
	var automatic: Dictionary = _runtime.call("request_operation", "space_set_orbit_automatic", {"craft_id": _craft_id, "enabled": true})
	_check(bool(automatic.get("ok", false)), scenario_id + " Automatik eingestellt (%s)" % str(automatic))
	await _wait(func(): return _transit_status() == "flying" or String(_space().get("phase", "")) == "orbit", 10000, "Automatik fliegt")
	print("ANFLUG_DOPPELKLICK_TRANSIT ", _transit_status(), " phase=", String(_space().get("phase", "")))
	if _variant == "pending":
		_click("waehrend_automatik")
	_double_click_after_arrival()
	if _variant == "arrived":
		await _wait(func(): return _clicker_done, 120000, "Doppelklick nach Ankunft")
	var phase := String(_space().get("phase", ""))
	return {"ok": phase == "approach" or _transit_status() == "flying" or _flow.get("_active_mission") != null, "pending": _transit_status() == "flying"}


func _double_click_after_arrival() -> void:
	await _wait(func(): return _transit_status() in ["arrived", "manual", ""] or String(_space().get("phase", "")) != "orbit", 120000, "Automatik am Planetentor angekommen")
	print("ANFLUG_DOPPELKLICK_ANKUNFT transit=", _transit_status(), " phase=", String(_space().get("phase", "")))
	# Wie der Spieler: noch einmal klicken, schnell zweimal hintereinander (gleiches Bild und naechstes Bild).
	_click("nach_automatik_1")
	_click("nach_automatik_2")
	await process_frame
	_click("nach_automatik_3")
	for i in 30: await process_frame
	_click("nach_automatik_4")
	_clicker_done = true


func _finish_probe() -> void:
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)

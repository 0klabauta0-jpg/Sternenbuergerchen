extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## GEFECHTS_SAVE_FORTSETZEN_2026_12_04: echter Aussenposten-Einsatz (outpost_recovery, ein Wachposten) vor dem ersten Feindkontakt.
## Ablauf: neue Kampagne -> Abflug, Sprung, Landung -> Speichern ueber das Spielmenue -> Einsatzszene und Ablauf verwerfen ->
## Fortsetzen aus der geschriebenen Datei -> Gegner und Crew vergleichen -> erneut speichern -> echter Vormarsch bis zum Feindkontakt ->
## Speichern muss dann mit eigenem Grund abgelehnt werden und die zuletzt geschriebene Datei bleibt bytegleich.
## Testaufbau (kein Pruefgegenstand): satellite_recovery wird ueber die echten Kampagnenbefehle ohne Flug abgeschlossen; die Landestelle
## wird ueber die echte Landepruefung gesucht; die Wache wird vor dem ersten Speichern ueber die Befehlswarteschlange versetzt; eine
## Sichtmeldung (4a) und das Aufbau-Gedaechtnis der frischen Szene (5) kommen ueber die Methoden des Drivers. Der Feindkontakt in 4b
## entsteht durch echten Vormarsch. Keine gesetzten Positionen, Treffer, Zeiten oder Ergebnisse.
## Nur mit Wegwerfprofil (review2_isolated_user_guard): APPDATA unter %TEMP%/sb_*, SB_REVIEW2_USER_DIR gesetzt.
const ISO = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ACTIVE_STORE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const ENEMY_GATE = preload("res://scripts/mission/mission_enemy_precontact_checkpoint.gd")
const STABLE = preload("res://scripts/mission/stable_mission_lifecycle_checkpoint.gd")
const ENEMY_ID := "outpost_recovery_guard_01"
const OUTPOST_MAP := "res://maps/trade_outpost.json"
const SAVE_WAIT_REASONS := ["checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup", "mission_lifecycle_busy", "mission_movement_pending", "transport_transition_pending", "movement_save_pending_stop"]
const DRIVER_FIELDS := ["_detection_progress", "_last_contact", "_last_contact_pair", "_attack_contact_ids", "_recent_fire_events", "_combat_outcome_by_fire_event_id", "_enemy_security_states_by_group_id", "_enemy_team_tactics_states_by_group_id", "_enemy_patrol_paths_by_unit_id", "_mission_interaction_runtime_states", "_mission_scenario_runtime_step_states", "_queued_bleedout_by_unit_id", "_bounty_seen_fit", "_bounty_out", "_enemy_reposition_ready_at_tick", "_enemy_limbo_behavior_decisions"]

func _run() -> void:
	if not ISO.verdict_from_environment().get("ok", false):
		printerr("GEFECHTS_SAVE isolated throwaway profile required: ", ISO.verdict_from_environment())
		quit(2)
		return
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow); current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _finish(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").get("selected_craft", {})
	_craft_id = String(craft.get("id", "")); _pilot_id = String(craft.get("pilot_id", ""))
	if not _check(_complete_predecessor(), "Testaufbau: Vorgaengerauftrag ueber die Kampagnenbefehle mit Beleg abgeschlossen"): await _finish(); return
	var payload: Array = craft.get("payload_fireteam_ids", [])
	if not _check(not _craft_id.is_empty() and not payload.is_empty(), "echtes Schiff und Trupp vorhanden"): await _finish(); return
	_team_id = String(payload[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").get("fireteams", [])):
		if String(team.get("id", "")) == _team_id:
			for member: Dictionary in Array(team.get("members", [])): _crew_ids.append(String(member.id))
	var home_saved: Dictionary = _flow.get("_campaign_start").save_home_checkpoint(_flow, _runtime, true)
	if not _check(home_saved.get("ok", false), "Basisstand vor dem Abflug gespeichert (%s)" % String(home_saved.get("reason", "ok"))): await _finish(); return
	if not _check(_screen.call("request_operation", "accept_job", {"job_id":"outpost_recovery", "request_id":"gefechts-save:accept"}).get("ok", false), "Aussenposten-Auftrag regulaer angenommen"): await _finish(); return
	if not _check(_screen.call("request_operation", "select_destination", {"location_id":"trade_outpost", "job_id":"outpost_recovery", "request_id":"gefechts-save:dest"}).get("ok", false), "Ziel Handelsaussenposten gewaehlt"): await _finish(); return
	if not await _launch_and_land("outpost_recovery", OUTPOST_MAP): await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var enemy: Node = mission.get_node("SimulationRoot").get_unit_registry().get_unit(ENEMY_ID)
	if not _check(is_instance_valid(enemy) and String(enemy.call("get_team_id")) != "team_alpha", "echter Gegner steht im autoritativen Register"): await _finish(); return
	_check(not FileAccess.file_exists(ACTIVE_STORE.DEFAULT_PATH), "vor dem ersten Speichern gibt es keinen Einsatzstand")

	var sim: Node = mission.get_node("SimulationRoot")
	var start_guard_pos: Vector2 = (enemy as Node2D).global_position

	# 0. Speichern direkt nach der Landung, ohne Spielerbefehl (docs/tasks/LANDUNG_SICHERUNG_BELEGTES_FELD_2026_12_04.md).
	var landing_save: Dictionary = await _save_when_stable(30000)
	_print_diagnostic("LANDING_SAVE", landing_save)
	if not _check(landing_save.get("ok", false), "nach der Landung ohne Spielerbefehl ist Speichern ueber das Spielmenue moeglich (%s)" % String(landing_save.get("reason", "ok"))): await _finish(); return

	# Testaufbau (Gegnerzustand): Die Wache weicht vor dem Speichern ohne Kontakt vom Szenariostart ab: ein Bewegungsbefehl ueber die
	# Befehlswarteschlange der Simulation. Eine frische Szene baut sie am Startfeld auf. Schaden ist hier kein ehrlicher Testaufbau: ein
	# Treffer loest die Ausweichreaktion der Gegner aus (_try_reposition_enemy_on_damage, _enemy_reposition_ready_at_tick), und das
	# Speichern lehnt danach zu Recht mit mission_enemy_contact_unsupported ab (Lauf red2_2, 04.12.).
	var guard_goal: Vector2 = _walkable_near(sim, start_guard_pos + Vector2(260.0, 0.0))
	sim.enqueue_command({"command_type":"move_to_position", "unit_id":ENEMY_ID, "team_id":String(enemy.call("get_team_id")), "target_position":guard_goal, "command_token":"gefechts-save:guard-move", "priority":13, "move_speed_factor":0.6})
	await _wait(func(): return (enemy as Node2D).global_position.distance_to(start_guard_pos) > 100.0 and not bool(sim.get_hex_unit_state(ENEMY_ID).get("movement_state", {}).get("moving", true)), 90000, "Testaufbau: Wache steht nicht mehr am Startfeld")

	# 1. Speichern vor dem Feindkontakt ueber den Spielweg (Escape-Menue).
	var saved: Dictionary = await _save_when_stable()
	_print_diagnostic("FIRST_SAVE", saved)
	if not _check(saved.get("ok", false), "Einsatz mit Gegner vor dem Feindkontakt wird gespeichert (%s)" % String(saved.get("reason", "ok"))): await _finish(); return
	var wire: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACTIVE_STORE.DEFAULT_PATH))
	var components: Dictionary = wire.get("components", {}) if wire is Dictionary else {}
	_check(Dictionary(components.get("actors", {}).get("actors", {})).has(ENEMY_ID), "geschriebene Datei enthaelt den Akteursblock des Gegners")
	_check(Array(Dictionary(components.get("enemies", {})).get("unit_ids", [])) == [ENEMY_ID], "geschriebene Datei nennt den Gegner im Gegnerblock")
	var before := _actor_states(mission)
	var before_tick: int = int(mission.get_node("SimulationRoot").get("tick_counter"))

	_check(Vector2(before[ENEMY_ID].position).distance_to(start_guard_pos) > 100.0, "Testaufbau: gespeicherte Wache weicht vom Szenariostart ab (%s statt %s)" % [before[ENEMY_ID].position, start_guard_pos])

	# 2. Szene und Ablauf verwerfen, aus der geschriebenen Datei fortsetzen.
	if not await _continue_from_file(false): await _finish(); return
	mission = _flow.get("_active_mission")
	var after := _actor_states(mission)
	_check(after.keys().size() == before.keys().size() and after.has(ENEMY_ID), "dieselben Akteure inklusive Gegner nach dem Fortsetzen (%s)" % str(after.keys()))
	for id in before:
		var a: Dictionary = before[id]; var b: Dictionary = after.get(id, {})
		_check(not b.is_empty() and Vector2(a.position).distance_to(Vector2(b.position)) < 0.1 and a.health == b.health and a.vital == b.vital and a.team == b.team, "Lage, Gesundheit, Zustand und Team erhalten: " + id)
		_check(not b.is_empty() and a.command == b.command, "Befehl erhalten: " + id)
	var restored_guard: Dictionary = after.get(ENEMY_ID, {})
	_check(not restored_guard.is_empty() and Vector2(restored_guard.position).distance_to(start_guard_pos) > 100.0 and Vector2(restored_guard.position).distance_to(Vector2(before[ENEMY_ID].position)) < 0.1, "Wache nach dem Fortsetzen in der gespeicherten Lage, nicht in der frischen Startlage (%s, Start %s)" % [restored_guard.get("position"), start_guard_pos])
	_check(int(mission.get_node("SimulationRoot").get("tick_counter")) >= before_tick, "Simulationstakt laeuft ab dem gespeicherten Stand weiter")
	_check(String(_campaign().jobs.outpost_recovery.status) == "active", "Auftrag bleibt aktiv")

	# 3. Erneut speichern (weiter vor dem Kontakt).
	var first_bytes: PackedByteArray = FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH)
	var resaved: Dictionary = await _save_when_stable()
	_print_diagnostic("SECOND_SAVE", resaved)
	_check(resaved.get("ok", false) and FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH) != first_bytes, "fortgesetzter Einsatz speichert erneut (%s)" % String(resaved.get("reason", "ok")))

	# 4a. Kurzer Sichtkontakt, Sicht wieder verloren: Die Erkennung (_detection_progress) ist danach leer, der Kontaktspeicher des Drivers
	# fuehrt die Wache aber als zuletzt gesehen (ContactTracker: SPOTTED, dann LOST). Seit GEFECHTS_SAVE_FEUERPAUSE_2026_12_05 ist das
	# eine Feuerpause ohne Schuss: Speichern gelingt, der Kontaktspeicher steht im Kampfgedaechtnis-Block und kommt beim Fortsetzen (5)
	# so zurueck. Testaufbau: eine Sichtmeldung ueber ContactTracker.update, wie sie _update_contact_tracking in einem Sicht-Takt abgibt.
	var controller: Node = mission.get_node("TacticalController")
	var driver: Node = mission.get_node("CombatLoopDriver")
	var live_sim: Node = mission.get_node("SimulationRoot")
	var live_guard: Node2D = live_sim.get_unit_registry().get_unit(ENEMY_ID)
	var leader: Node = live_sim.get_unit_registry().get_unit(_crew_ids[0])
	driver.get("_contact_tracker").call("update", int(live_sim.get("tick_counter")), [{"fireteam_id":String(leader.call("get_fireteam_id")), "unit_id":ENEMY_ID, "team_id":String(live_guard.call("get_team_id")), "last_known_position":live_guard.global_position, "detection_complete":false}], [], {})
	await _wait(func(): return Array(driver.call("get_contact_snapshot")).any(func(c): return String(c.get("detection_state", "")) == "lost"), 30000, "Testaufbau: Wache steht als zuletzt gesehen im Kontaktspeicher")
	_check(Dictionary(driver.get("_detection_progress")).is_empty() and int(driver.get("_next_fire_event_sequence")) == 1, "Testaufbau: keine laufende Erkennung, kein Schuss")
	var sight_bytes: PackedByteArray = FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH)
	var sight_save: Dictionary = await _save_when_stable()
	_print_diagnostic("SIGHT_SAVE", sight_save)
	_check(sight_save.get("ok", false) and FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH) != sight_bytes, "nach Sichtkontakt mit verlorener Sicht (Feuerpause ohne Schuss) wird gespeichert (%s)" % String(sight_save.get("reason", "ok")))
	var sight_contacts: Array = _contact_view(driver)
	var sight_wire: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACTIVE_STORE.DEFAULT_PATH))
	_check(not sight_contacts.is_empty() and sight_wire is Dictionary and String(Dictionary(sight_wire.get("components", {}).get("combat_memory", {})).get("schema", "")) == "mission_combat_memory.v1", "Datei traegt den Kampfgedaechtnis-Block mit dem Kontakt 'zuletzt gesehen'")

	# 4b. Weiterspielen bis zum echten Feindkontakt; danach bleibt die Sperre mit eigenem Grund.
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	_check(controller.call("set_selected_fireteams_fire_rule", "free"), "Feuerfreigabe regulaer angenommen")
	# Ziel ist die Wache dort, wo sie nach dem Testaufbau steht (nicht ihr Kartenmarker). Lauf green2_2 (05.12.): Mit dem Marker als Ziel
	# blieb der Trupp ohne den frueheren Behelf in Phase 1 des Vorgehens stehen; der Pilot hatte ein Ziel im Feld des Anfuehrers.
	var enemy_target: Vector2 = live_guard.global_position
	if not _check(controller.call("issue_right_click_command_for_test", enemy_target, "take", false), "Vormarsch auf die Wache geplant"): await _finish(); return
	if not _check(controller.call("execute_selected_fireteam_orders"), "GO fuer den Vormarsch angenommen"): await _finish(); return
	if not await _wait(func(): return not Dictionary(driver.get("_detection_progress")).is_empty() or not Dictionary(driver.get("_last_contact")).is_empty() or int(driver.get("_next_fire_event_sequence")) > 1, 300000, "echter Feindkontakt entsteht im laufenden Spiel"):
		_print_diagnostic("CONTACT_TIMEOUT", {})
		await _finish(); return
	var contact_bytes: PackedByteArray = FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH)
	var refused: Dictionary = _flow.get("_campaign_start").save_active_checkpoint(_flow, _runtime, true)
	_print_diagnostic("CONTACT_SAVE", refused)
	_check(not refused.get("ok", false) and String(refused.get("reason", "")) == "mission_fire_pause_required", "bei laufender Erkennung oder Schuss wird Speichern mit eigenem Grund abgelehnt (%s)" % String(refused.get("reason", "ok")))
	_check(FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH) == contact_bytes, "abgelehnter Speicherversuch laesst den letzten Einsatzstand bytegleich")
	var text: String = load("res://scripts/meta/campaign_save_projection.gd").blocked_text(String(refused.get("reason", "")))
	_check(text.contains("Feuerpause") and text.contains("zuletzt gespeicherte Stand"), "Ablehnung nennt Feuerpause und den geltenden letzten Stand: " + text)

	# 5. Fortsetzen, waehrend die frische Szene beim verdeckten Aufbau Kampfgedaechtnis bildet. Testaufbau: Erkennung und Sichtmeldung
	# ueber die Methoden des Drivers in jedem Aufbau-Physikbild, als stuende die Crew am Startpunkt in Sichtweite der Wache.
	# Der gespeicherte Stand ist gueltig; das Fortsetzen darf daran nicht scheitern und der Stand beginnt ohne dieses Gedaechtnis.
	var file_state: Dictionary = _file_actor_states()
	if not await _continue_from_file(true): await _finish(); return
	_check(_fresh_injections >= 1, "Testaufbau: frische Szene bekam Kampfgedaechtnis beim Aufbau (%d Physikbilder)" % _fresh_injections)
	mission = _flow.get("_active_mission")
	driver = mission.get_node("CombatLoopDriver")
	var fresh_guard: Dictionary = _actor_states(mission).get(ENEMY_ID, {})
	_check(not fresh_guard.is_empty() and Vector2(fresh_guard.position).distance_to(Vector2(file_state.get(ENEMY_ID, {}).get("position", Vector2.INF))) < 0.1, "nach dem Fortsetzen mit Aufbau-Gedaechtnis steht die Wache wie gespeichert")
	_check(Dictionary(driver.get("_detection_progress")).is_empty(), "Aufbau-Erkennung der frischen Szene ist nach dem Fortsetzen verworfen")
	_check(JSON.stringify(_contact_view(driver), "", true) == JSON.stringify(sight_contacts, "", true), "Kontaktspeicher ist der gespeicherte, nicht der des Aufbaus: %s -> %s" % [sight_contacts, _contact_view(driver)])
	await _finish()

## Kontaktspeicher ohne Altersangaben (die laufen mit dem Takt weiter).
func _contact_view(driver: Node) -> Array:
	var contacts: Array = []
	for entry: Dictionary in Array(driver.call("get_contact_snapshot")):
		contacts.append({"fireteam_id":entry.get("fireteam_id"), "unit_id":entry.get("unit_id"), "detection_state":entry.get("detection_state"), "last_known_position":entry.get("last_known_position"), "last_seen_tick":entry.get("last_seen_tick")})
	return contacts

var _fresh_driver: Node = null
var _fresh_injections := 0

## Fortsetzen aus der geschriebenen Datei mit frischem Ablauf; optional mit dem Aufbau-Gedaechtnis aus Schritt 5.
func _continue_from_file(inject_fresh_memory: bool) -> bool:
	_flow.queue_free()
	await process_frame
	_fresh_driver = null
	_fresh_injections = 0
	if inject_fresh_memory:
		node_added.connect(_on_fresh_node_added)
		physics_frame.connect(_inject_fresh_memory)
	START.request_start(self, "campaign", "continue")
	_flow = FLOW.instantiate(); root.add_child(_flow); current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	var decided: bool = await _wait(func(): return bool(_flow.get_meta("campaign_active_restore_complete", false)) or _flow.has_meta("campaign_active_restore_error"), 60000, "Fortsetzen erreicht eine Entscheidung")
	if inject_fresh_memory:
		node_added.disconnect(_on_fresh_node_added)
		physics_frame.disconnect(_inject_fresh_memory)
	if not decided: return false
	if not _check(bool(_flow.get_meta("campaign_active_restore_complete", false)) and is_instance_valid(_flow.get("_active_mission")), "Einsatz mit Gegner wird beim Fortsetzen aufgebaut" + (" (mit Aufbau-Gedaechtnis)" if inject_fresh_memory else "")):
		print("RESTORE_FAILURE ", _flow.get_meta("campaign_active_restore_error", {}))
		return false
	return true

func _on_fresh_node_added(node: Node) -> void:
	if node.name == "CombatLoopDriver" and _fresh_driver == null: _fresh_driver = node

func _inject_fresh_memory() -> void:
	if not is_instance_valid(_fresh_driver) or not _fresh_driver.is_inside_tree() or bool(_flow.get_meta("campaign_active_restore_complete", false)): return
	var sim: Node = _fresh_driver.get_parent().get_node_or_null("SimulationRoot")
	if sim == null or not sim.has_method("get_unit_registry"): return
	var friendly: Node = sim.get_unit_registry().get_unit(_crew_ids[0])
	var guard: Node = sim.get_unit_registry().get_unit(ENEMY_ID)
	if not is_instance_valid(friendly) or not is_instance_valid(guard): return
	_fresh_driver.call("_start_or_continue_detection", friendly, _crew_ids[0], ENEMY_ID)
	var tracker: Variant = _fresh_driver.get("_contact_tracker")
	if tracker != null: tracker.call("update", int(sim.get("tick_counter")), [{"fireteam_id":String(friendly.call("get_fireteam_id")), "unit_id":ENEMY_ID, "team_id":String(guard.call("get_team_id")), "last_known_position":(guard as Node2D).global_position, "detection_complete":false}], [], {})
	_fresh_injections += 1

## Akteurslagen aus der zuletzt geschriebenen Einsatzdatei (Akteursblock), ohne Szene.
func _file_actor_states() -> Dictionary:
	var result := {}
	var wire: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACTIVE_STORE.DEFAULT_PATH))
	var actors: Variant = wire.get("components", {}).get("actors", {}).get("actors", {}) if wire is Dictionary else {}
	if not actors is Dictionary: return result
	var codec = load("res://scripts/mission/checkpoint_value_codec.gd")
	for id in actors:
		var record: Variant = actors[id]
		var decoded: Dictionary = codec.decode_value(record.get("payload")) if record is Dictionary else {}
		if decoded.get("ok", false) and decoded.value is Dictionary and decoded.value.get("position") is Vector2: result[id] = {"position":decoded.value.position}
	return result

## Testaufbau: satellite_recovery ueber dieselben Kampagnenbefehle wie im Spiel abschliessen (Annahme, Abflugbindung, Aktivierung,
## Abschluss mit Laufzeitbeleg, Hochladen, Belohnung); nur der Flug dorthin wird ausgelassen. Erzeugt einen gueltigen Abschlussbeleg.
func _complete_predecessor() -> bool:
	var job_id := "satellite_recovery"
	var job: Dictionary = Dictionary(_campaign().get("jobs", {})).get(job_id, {})
	var steps: Array = Array(job.get("required_step_ids", []))
	var results: Array = []
	results.append(_runtime.call("_commit", "singleplayer_campaign", "accept_job", {"job_id":job_id}, "gefechts-save:pre:accept", {}))
	# Einfuehrungsstufe 0 (base_ready): angenommener Auftrag, Crew an Bord - wie vor einem echten ersten Abflug.
	_runtime.call("observe_campaign_progress")
	results.append(_runtime.call("_commit", "singleplayer_campaign", "bind_departure", {"craft_id":_craft_id, "origin_location_id":"homebase", "destination_location_id":String(job.get("location_id", "")), "landing_pad_id":"homebase_pad_01", "job_id":job_id}, "gefechts-save:pre:bind", {"departure_authorized":true}))
	results.append(_runtime.call("_commit", "singleplayer_campaign", "activate_job", {"job_id":job_id, "craft_id":_craft_id}, "gefechts-save:pre:activate", {"departure_authorized":true}))
	results.append(_runtime.call("_commit", "singleplayer_campaign", "complete_job", {"job_id":job_id, "craft_id":_craft_id}, "gefechts-save:pre:complete", {"runtime_evidence":{"scenario_id":String(job.get("scenario_id", job_id)), "result":"victory", "mission_scenario_runtime_gates":{"all_gates_complete":true, "completed_step_ids":steps}}}))
	var upload: Dictionary = _runtime.call("_commit", "singleplayer_campaign", "upload_job", {"job_id":job_id}, "gefechts-save:pre:upload", {"at_station":true, "chip_at_home":true})
	results.append(upload)
	if upload.get("completion_receipt") is Dictionary: results.append(_runtime.call("_book_job_reward", upload.completion_receipt))
	# Die Einfuehrung rueckt wie nach einer echten Heimkehr anhand der Kampagnenfakten vor.
	_runtime.call("observe_campaign_progress")
	var ok: bool = results.all(func(r): return r is Dictionary and r.get("ok", false))
	if not ok or String(Dictionary(_campaign().jobs.get(job_id, {})).get("status", "")) != "completed": print("GEFECHTS_SAVE_PREDECESSOR ", results, " status=", Dictionary(_campaign().jobs.get(job_id, {})).get("status", ""))
	return ok and String(Dictionary(_campaign().jobs.get(job_id, {})).get("status", "")) == "completed"

## Naechstes begehbares Feld (Bodenraster der Simulation) zu einem Punkt, Suche in Ringen bis 6 Felder.
func _walkable_near(sim: Node, point: Vector2) -> Vector2:
	var terrain: Node = sim.get_hex_ground_terrain_registry()
	var registry: Node = sim._hex_ground_registry
	var start: Vector2i = registry.call("world_to_grid", point)
	for radius in range(0, 7):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius: continue
				var grid := start + Vector2i(dx, dy)
				if terrain.call("is_walkable", grid): return registry.call("grid_to_world", grid)
	return Vector2(INF, INF)

func _save_when_stable(timeout_msec: int = 90000) -> Dictionary:
	var menu: Node = root.get_node("GlobalEscapeMenu")
	var result: Dictionary = menu.call("save_current_mission_slot")
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not result.get("ok", false) and Time.get_ticks_msec() < deadline and String(result.get("reason", "")) in SAVE_WAIT_REASONS:
		await create_timer(0.1).timeout
		result = menu.call("save_current_mission_slot")
	return result

func _actor_states(mission: Node) -> Dictionary:
	var result := {}
	for actor in mission.get_node("SimulationRoot").get_unit_registry().get_all_units():
		if not is_instance_valid(actor): continue
		var command: Variant = actor.call("get_current_unit_command")
		result[String(actor.get("unit_id"))] = {"position":actor.global_position, "health":actor.call("get_health"), "vital":actor.call("get_vital_state"), "team":String(actor.call("get_team_id")), "command":JSON.stringify(command.to_dict(), "", true) if command != null else ""}
	return result

func _print_diagnostic(label: String, result: Dictionary) -> void:
	var mission: Node = _flow.get("_active_mission")
	if not is_instance_valid(mission): return
	var driver: Node = mission.get_node("CombatLoopDriver")
	var sizes := {}
	for field in DRIVER_FIELDS:
		var value: Variant = driver.get(field)
		sizes[field] = value.size() if value is Dictionary or value is Array else str(value)
	var waves: Node = driver.call("_get_enemy_wave_controller") if driver.has_method("_get_enemy_wave_controller") else null
	var wave_info := {}
	if is_instance_valid(waves):
		wave_info = {"units":Array(waves.get("_enemy_units")).size(), "total":waves.call("get_total_wave_count"), "current":waves.get("_current_wave_number"), "delay":waves.get("first_wave_delay_seconds"), "preview":waves.get("preview_mode")}
		var registry: Node = mission.get_node("SimulationRoot").get_unit_registry()
		if driver.has_method("get_checkpoint_fire_pause_blocker"): wave_info["memory_blocker"] = driver.call("get_checkpoint_fire_pause_blocker")
		var tracker: Variant = driver.get("_contact_tracker")
		wave_info["contact_tracker"] = [Dictionary(tracker.get("_entries_by_key")).size(), Dictionary(tracker.get("_relay_queue_by_key")).size()] if tracker != null else "null"
		var overwatch: Variant = driver.get("_overwatch_controller")
		wave_info["overwatch_locks"] = [Dictionary(overwatch.get("_member_ready_tick_by_unit_id")).size(), Dictionary(overwatch.get("_normal_fire_ready_tick_by_unit_id")).size()] if overwatch != null else "null"
		wave_info["attack_warmed"] = Dictionary(driver.get("_attack_warmed_ids")).size()
		wave_info["suppression_slots"] = str(driver.get("_suppression_slot_count_by_unit_id")).left(120)
		var ammo: Variant = driver.get("_ammo_state")
		wave_info["ammo_shots"] = str(ammo.get("_shots")).left(200) if ammo != null else "null"
		var sim: Node = mission.get_node("SimulationRoot")
		var lifecycle := STABLE.new()
		var controller: Node = mission.get_node_or_null("TacticalController")
		if controller != null and controller.get("_fireteam_movement_controller") != null: wave_info["movement_snapshot"] = str(controller.get("_fireteam_movement_controller").get_state_snapshot()).left(300)
		for actor in registry.get_all_units():
			var uid := String(actor.call("get_unit_id"))
			var command: RefCounted = actor.get_current_unit_command() if actor.has_method("get_current_unit_command") else null
			if command != null and String(command.get("command_type")) == "move_to_position":
				var terrain: Node = sim.get_hex_ground_terrain_registry()
				var target_grid: Vector2i = sim._hex_ground_registry.call("world_to_grid", command.target_position)
				var goal: Vector2i = sim._hex_movement_runtime.effective_goal_for(uid, String(command.command_token), target_grid)
				wave_info["move_" + uid] = {"target_grid":target_grid, "goal":goal, "walkable":terrain.call("is_walkable", goal) if terrain != null and terrain.has_method("is_walkable") else "?", "readout":str(sim.get_hex_movement_readout(uid)).left(400), "token_latest":sim._latest_command_token_by_unit_id.get(uid, ""), "token_committed":sim._committed_command_token_by_unit_id.get(uid, "")}
				var mask: Dictionary = controller.call("get_ground_ship_blocked_cells") if controller != null and controller.has_method("get_ground_ship_blocked_cells") else {}
				var planning: Dictionary = sim.get_hex_ground_planning_snapshot()
				var occupant := ""
				for other_id in Dictionary(planning.get("units_by_id", {})):
					if planning.units_by_id[other_id].get("grid") == goal: occupant = String(other_id)
				wave_info["move_cause_" + uid] = {"in_ship_mask":Array(mask.get("blocked_cells", [])).has(goal), "ship_mask_ok":mask.get("ok"), "ship_mask_cells":Array(mask.get("blocked_cells", [])).size(), "admission_slot":Dictionary(planning.get("admission_slots_by_grid", {})).get(goal, null), "occupant":occupant}
			wave_info["stable_" + uid] = [String(command.get("command_type")) if command != null else "", lifecycle._command_is_stable(sim, actor, command) if command != null else true, str(sim.get_hex_unit_state(uid)).left(300)]
		for actor in registry.get_all_units():
			if bool(actor.get("_contact_active")) or not String(actor.get("_contact_target_id")).is_empty(): wave_info["contact_" + String(actor.call("get_unit_id"))] = [actor.get("_contact_active"), actor.get("_contact_target_id")]
		for unit in waves.get("_enemy_units"):
			if is_instance_valid(unit):
				var uid := String(unit.call("get_unit_id"))
				wave_info[uid] = {"registered":registry.get_unit(uid) == unit, "team":unit.call("get_team_id"), "inside":unit.is_inside_tree(), "queued":unit.is_queued_for_deletion(), "vital":unit.get("_vital_state") if "_vital_state" in unit else "?", "process":unit.process_mode, "visible":unit.get("visible")}
			else:
				wave_info["invalid_%d" % wave_info.size()] = true
	print("GEFECHTS_SAVE_", label, "_ENEMY gate=", ENEMY_GATE.classify(mission.get_node("SimulationRoot"), driver), " waves=", wave_info)
	print("GEFECHTS_SAVE_", label, " result=", result, " fire_seq=", driver.get("_next_fire_event_sequence"), " driver=", sizes, " actors=", _actor_states(mission))

## Landeplatz: Der Marker spawn_alpha liegt auf einem abgetrennten Gelaendeteil (siehe review_v4_outpost_chip_alternate_lz_probe).
## Gewaehlt wird das der Wache naechste Feld ausserhalb ihrer Sichtweite (1800 bis 2600 Einheiten), auf dem die echte Landepruefung des
## Spiels (_validate_campaign_field_lz) besteht. So beginnt der Einsatz vor dem Feindkontakt und der Trupp kann die Wache zu Fuss erreichen.
func _landing_target(map) -> Vector2:
	var controller: Node = _flow.get("_active_mission").get_node("TacticalController")
	var guard: Vector2 = map.get_marker_position("spawn_enemy_defense")
	var candidates: Array = []
	for tile in map.get_tiles():
		var d: float = tile.world_position.distance_to(guard)
		if d >= 1800.0 and d <= 2600.0: candidates.append([d, tile.world_position])
	candidates.sort_custom(func(a, b): return a[0] < b[0])
	var tried := 0
	for entry in candidates:
		tried += 1
		if tried > 4000: break
		if bool(controller.call("_validate_campaign_field_lz", entry[1]).get("ok", false)):
			print("GEFECHTS_SAVE_LANDING guard=", guard, " chosen=", entry[1], " distance=", snappedf(entry[0], 0.1), " tried=", tried)
			return entry[1]
	_check(false, "gueltiges Landefeld ausserhalb der Sichtweite der Wache")
	return map.get_marker_position("spawn_alpha")

func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)

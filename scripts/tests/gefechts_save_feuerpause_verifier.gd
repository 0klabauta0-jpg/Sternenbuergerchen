extends "res://scripts/tests/gefechts_save_fortsetzen_verifier.gd"
## GEFECHTS_SAVE_FEUERPAUSE_2026_12_05 (Option c): echter Aussenposten-Einsatz (outpost_recovery, ein Wachposten) mit Schusswechsel.
## Ablauf: neue Kampagne -> Abflug, Sprung, Landung -> Speichern nach der Landung -> Feuerfreigabe und echter Vormarsch bis zum ersten
## Schuss -> Speichern im Schusswechsel muss mit mission_fire_pause_required ablehnen (Datei bytegleich, Satz nennt die Feuerpause) ->
## nach einem Treffer auf die Wache: Feuer halten und Rueckzug ueber echte Befehle -> Speichern gelingt, sobald die Feuerpause besteht ->
## Einsatzszene und Ablauf verwerfen, Fortsetzen aus der Datei -> Gegner, Munition, Kontaktspeicher und Kampfgedaechtnis vergleichen ->
## erneut speichern -> Regelprobe "Gegner in Sicht ohne Schuss" -> Wache im echten Gefecht ausschalten, Rueckzug, Speichern in der
## Pause -> Fortsetzen: Wache bleibt ausgeschaltet, Kopfgeld und Abschussmeldung je einmal -> erneut speichern.
## Testaufbau (kein Pruefgegenstand): wie gefechts_save_fortsetzen_verifier (Vorgaenger ueber Kampagnenbefehle, Landestelle ueber die
## echte Landepruefung). Feuer, Treffer, Rueckzug und Pause entstehen im laufenden Spiel; keine gesetzten Zustaende am Driver vorbei.
## Nur mit Wegwerfprofil (review2_isolated_user_guard): APPDATA unter %TEMP%/sb_*, SB_REVIEW2_USER_DIR gesetzt.

const PAUSE_WAIT_REASONS := ["mission_fire_pause_required", "mission_bleedout_pending", "checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup", "mission_lifecycle_busy", "mission_movement_pending", "transport_transition_pending", "movement_save_pending_stop"]

func _run() -> void:
	if not ISO.verdict_from_environment().get("ok", false):
		printerr("GEFECHTS_FEUERPAUSE isolated throwaway profile required: ", ISO.verdict_from_environment())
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
	# Testaufbau: Die Startcrew ist unbewaffnet. Wie ein Spieler vor dem Abflug: Pistolen aus dem Basislager ausruesten (echter Befehl).
	var armed := 0
	var to_arm: Array = _crew_ids.duplicate()
	if not _pilot_id.is_empty() and not to_arm.has(_pilot_id): to_arm.append(_pilot_id)
	for uid: String in to_arm:
		var gear: Dictionary = _screen.call("request_operation", "inventory_equip", {"unit_id":uid, "craft_id":_craft_id, "source_container_id":"base:homebase", "item_id":"pistol", "slot":"weapon_1"})
		print("GEFECHTS_FEUERPAUSE_EQUIP ", uid, " ", gear.get("ok", false), " ", gear.get("reason", ""))
		if gear.get("ok", false): armed += 1
	if not _check(armed >= 1, "Testaufbau: mindestens ein Crewmitglied traegt eine Pistole aus dem Basislager (%d)" % armed): await _finish(); return
	var home_saved: Dictionary = _flow.get("_campaign_start").save_home_checkpoint(_flow, _runtime, true)
	if not _check(home_saved.get("ok", false), "Basisstand vor dem Abflug gespeichert (%s)" % String(home_saved.get("reason", "ok"))): await _finish(); return
	if not _check(_screen.call("request_operation", "accept_job", {"job_id":"outpost_recovery", "request_id":"feuerpause:accept"}).get("ok", false), "Aussenposten-Auftrag regulaer angenommen"): await _finish(); return
	if not _check(_screen.call("request_operation", "select_destination", {"location_id":"trade_outpost", "job_id":"outpost_recovery", "request_id":"feuerpause:dest"}).get("ok", false), "Ziel Handelsaussenposten gewaehlt"): await _finish(); return
	if not await _launch_and_land("outpost_recovery", OUTPOST_MAP): await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var sim: Node = mission.get_node("SimulationRoot")
	var driver: Node = mission.get_node("CombatLoopDriver")
	var controller: Node = mission.get_node("TacticalController")
	var guard: Node2D = sim.get_unit_registry().get_unit(ENEMY_ID)
	if not _check(is_instance_valid(guard) and String(guard.call("get_team_id")) != "team_alpha", "echter Gegner steht im autoritativen Register"): await _finish(); return
	var leader: Node2D = sim.get_unit_registry().get_unit(_crew_ids[0])
	var landing_pos: Vector2 = leader.global_position
	var guard_max_health: int = int(guard.call("get_health"))

	# 0. Speichern nach der Landung (Vor-Kontakt-Stand wie bisher).
	var landing_save: Dictionary = await _save_when_stable(30000)
	_print_diagnostic("FP_LANDING_SAVE", landing_save)
	if not _check(landing_save.get("ok", false), "nach der Landung ist Speichern moeglich (%s)" % String(landing_save.get("reason", "ok"))): await _finish(); return

	# 1. Echter Vormarsch mit Feuerfreigabe bis zum ersten Schuss.
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	_check(controller.call("set_selected_fireteams_fire_rule", "free"), "Feuerfreigabe regulaer angenommen")
	if not _check(controller.call("issue_right_click_command_for_test", guard.global_position, "take", false), "Vormarsch auf die Wache geplant"): await _finish(); return
	if not _check(controller.call("execute_selected_fireteam_orders"), "GO fuer den Vormarsch angenommen"): await _finish(); return
	if not await _wait(func(): return int(driver.get("_next_fire_event_sequence")) > 1, 300000, "echter Schusswechsel beginnt im laufenden Spiel"):
		_print_diagnostic("FP_FIRE_TIMEOUT", {})
		await _finish(); return

	# 2. Im Schusswechsel: Ablehnung mit eigenem Grund, Datei bytegleich, Satz nennt die Feuerpause.
	var exchange_bytes: PackedByteArray = FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH)
	var refused: Dictionary = _flow.get("_campaign_start").save_active_checkpoint(_flow, _runtime, true)
	_print_diagnostic("FP_EXCHANGE_SAVE", refused)
	_check(not refused.get("ok", false) and String(refused.get("reason", "")) == "mission_fire_pause_required", "im Schusswechsel wird Speichern mit mission_fire_pause_required abgelehnt (%s)" % String(refused.get("reason", "ok")))
	_check(FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH) == exchange_bytes, "abgelehnter Speicherversuch im Schusswechsel laesst den letzten Einsatzstand bytegleich")
	var text: String = load("res://scripts/meta/campaign_save_projection.gd").blocked_text(String(refused.get("reason", "")))
	_check(text.contains("Feuerpause") and text.contains("zuletzt gespeicherte Stand"), "Ablehnung nennt Feuerpause und den geltenden letzten Stand: " + text)
	var menu_refused: Dictionary = root.get_node("GlobalEscapeMenu").call("save_current_mission_slot")
	_check(not menu_refused.get("ok", false) and String(menu_refused.get("reason", "")) in ["mission_fire_pause_required", "mission_movement_pending", "mission_lifecycle_busy", "mission_planned_orders_unsupported"], "Spielmenue lehnt im Schusswechsel ebenfalls ab (%s)" % String(menu_refused.get("reason", "ok")))

	# 3. Bis zum Treffer auf die Wache weiterkaempfen, dann Feuer halten und Rueckzug zum Landeplatz (echte Befehle).
	if not await _wait(func(): return not is_instance_valid(guard) or int(guard.call("get_health")) < guard_max_health or String(guard.call("get_vital_state")) != "fit", 240000, "Wache wird im Schusswechsel getroffen"):
		_print_diagnostic("FP_HIT_TIMEOUT", {})
		await _finish(); return
	if not _check(is_instance_valid(guard) and String(guard.call("get_vital_state")) == "fit", "Testaufbau: Wache ist getroffen, aber kampffaehig (%s, %s)" % [guard.call("get_health") if is_instance_valid(guard) else "?", guard.call("get_vital_state") if is_instance_valid(guard) else "?"]):
		await _finish(); return
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	_check(controller.call("set_selected_fireteams_fire_rule", "hold"), "Feuer halten regulaer angenommen")
	if not _check(controller.call("issue_right_click_command_for_test", landing_pos, "move", false), "Rueckzug zum Landeplatz geplant"): await _finish(); return
	if not _check(controller.call("execute_selected_fireteam_orders"), "GO fuer den Rueckzug angenommen"): await _finish(); return
	# Zweitwaffe in der Hand (outcome.slot2) ist in dieser Pause nicht belegbar: Die Angriffsphase prueft jede Gelegenheit ueber
	# _ammo_unit_can_fire und kehrt mit geladener Hauptwaffe oder Reserve sofort auf Platz 1 zurueck (_ammo_review_return_to_main).
	# Belegt ist slot2 in einer Pause nur, wenn die Hauptwaffe leer ist und keine Reserve mehr hat. Ein Versuch mit Wechsel in der Pause
	# (05.12., Lauf n4) war 180 Takte spaeter wieder auf Platz 1; im Testaufbau gibt es keine Einheit ohne Reserve.

	# 4. Speichern in der Feuerpause (Spielmenue, so oft wie ein Spieler es versuchen wuerde).
	var paused_save: Dictionary = await _save_in_pause("FP_PAUSE_SAVE")
	if not _check(paused_save.get("ok", false), "nach Treffer, Rueckzug und Feuerpause ist Speichern ueber das Spielmenue moeglich (%s)" % String(paused_save.get("reason", "ok"))): await _finish(); return
	var pause_export: Dictionary = _saved_export.duplicate(true)
	var pause_tick: int = _saved_tick
	if _check(pause_export.get("ok", false), "Export des Kampfgedaechtnisses im Speicherbild (%s)" % String(pause_export.get("reason", "ok"))):
		_require_populated(pause_export.memory, "erste Pause", ["suppression", "last_contact", "last_contact_pair", "funk_last_attacker", "contacts", "acting_leads"])
		var adapter: Variant = driver.get("_enemy_limbo_behavior_adapter")
		print("GEFECHTS_FEUERPAUSE_ENEMY_DECISIONS adapter=", adapter != null, " evaluate=", adapter != null and adapter.has_method("evaluate"), " smoke=", driver.get("enemy_limbo_behavior_smoke_enabled"), " eintraege=", Dictionary(pause_export.memory.enemy_decisions).size())
	mission = _flow.get("_active_mission")
	sim = mission.get_node("SimulationRoot"); driver = mission.get_node("CombatLoopDriver")
	var save_tick: int = int(sim.get("tick_counter"))
	var last_shot: int = int(driver.get("_last_shot_tick")) if "_last_shot_tick" in driver else -1
	_check(last_shot >= 0 and save_tick - last_shot >= int(driver.get_script().get_script_constant_map().get("CHECKPOINT_FIRE_PAUSE_TICKS", 1 << 30)), "gespeichert erst nach der Feuerpause in Simulationsticks (Takt %d, letzter Schuss %d)" % [save_tick, last_shot])
	_check(not Dictionary(driver.get("_enemy_reposition_ready_at_tick")).is_empty(), "Testaufbau: Ausweichsperre der getroffenen Wache steht im Gedaechtnis und sperrt nicht mehr")
	var wire: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACTIVE_STORE.DEFAULT_PATH))
	var components: Dictionary = wire.get("components", {}) if wire is Dictionary else {}
	var memory_block: Dictionary = Dictionary(components.get("combat_memory", {}))
	_check(String(memory_block.get("schema", "")) == "mission_combat_memory.v1" and memory_block.get("tick") == Dictionary(components.get("lifecycle", {})).get("tick"), "Datei traegt den Kampfgedaechtnis-Block mit dem Takt des Lebenszyklus-Blocks")
	var before := _actor_states(mission)
	var before_memory := _memory_view(mission)
	print("GEFECHTS_FEUERPAUSE_BEFORE ", before_memory)
	_check(int(before[ENEMY_ID].health) < guard_max_health, "gespeicherte Wache ist verwundet (%s von %d)" % [before[ENEMY_ID].health, guard_max_health])
	_check(Array(before_memory.ammo.values()).any(func(a): return int(a.get("rounds", 0)) < int(a.get("magazine_size", 0))), "Testaufbau: mindestens ein Magazin ist angebrochen")
	_check(not Array(before_memory.contacts).is_empty(), "Testaufbau: Kontaktspeicher fuehrt die Wache als zuletzt gesehen")

	# 5. Szene und Ablauf verwerfen, aus der Datei fortsetzen.
	if not await _continue_from_file(false): await _finish(); return
	mission = _flow.get("_active_mission")
	var after := _actor_states(mission)
	var after_memory := _memory_view(mission)
	print("GEFECHTS_FEUERPAUSE_AFTER ", after_memory)
	_check(after.keys().size() == before.keys().size() and after.has(ENEMY_ID), "dieselben Akteure inklusive Gegner nach dem Fortsetzen (%s)" % str(after.keys()))
	for id in before:
		var a: Dictionary = before[id]; var b: Dictionary = after.get(id, {})
		_check(not b.is_empty() and Vector2(a.position).distance_to(Vector2(b.position)) < 0.1 and a.health == b.health and a.vital == b.vital and a.team == b.team, "Lage, Gesundheit, Zustand und Team erhalten: " + id)
		_check(not b.is_empty() and a.command == b.command, "Befehl erhalten: " + id)
	for id in before_memory.ammo:
		_check(JSON.stringify(before_memory.ammo[id], "", true) == JSON.stringify(after_memory.ammo.get(id, {}), "", true), "Munition erhalten (Magazin, Reserve, Zustand): %s %s -> %s" % [id, before_memory.ammo[id], after_memory.ammo.get(id, {})])
	_check(JSON.stringify(before_memory.shots, "", true) == JSON.stringify(after_memory.shots, "", true), "Schusszaehler erhalten")
	_check(JSON.stringify(before_memory.mission_ammo, "", true) == JSON.stringify(after_memory.mission_ammo, "", true), "Einsatz-Vorrat der Gegner erhalten: %s -> %s" % [before_memory.mission_ammo, after_memory.mission_ammo])
	_check(JSON.stringify(before_memory.contacts, "", true) == JSON.stringify(after_memory.contacts, "", true), "Kontaktspeicher erhalten: %s -> %s" % [before_memory.contacts, after_memory.contacts])
	_check(before_memory.fire_sequence == after_memory.fire_sequence and before_memory.last_shot == after_memory.last_shot, "Ereignisnummer und letzter Schuss erhalten")
	_check(JSON.stringify(before_memory.reposition, "", true) == JSON.stringify(after_memory.reposition, "", true), "Ausweichsperre der Wache erhalten")
	_check(JSON.stringify(before_memory.overwatch, "", true) == JSON.stringify(after_memory.overwatch, "", true), "Ueberwachungssperren erhalten")
	_check(JSON.stringify(before_memory.outcome, "", true) == JSON.stringify(after_memory.outcome, "", true), "Ausfaelle, Kopfgeld, Abschussmeldungen, Zweitwaffe und Erkennung erhalten: %s -> %s" % [before_memory.outcome, after_memory.outcome])
	_check(String(_campaign().jobs.outpost_recovery.status) == "active", "Auftrag bleibt aktiv")
	var restored_driver: Node = mission.get_node("CombatLoopDriver")
	var restored_export: Dictionary = restored_driver.call("export_checkpoint_combat_memory")
	var restored_tick: int = int(mission.get_node("SimulationRoot").get("tick_counter"))
	if _check(restored_export.get("ok", false), "Export des Kampfgedaechtnisses nach dem Fortsetzen (%s)" % String(restored_export.get("reason", "ok"))) and pause_export.get("ok", false):
		_compare_full_memory(pause_export.memory, restored_export.memory, restored_tick - pause_tick, "erste Pause")
	_check_no_replayed_funk(mission, "erste Pause")

	# 6. Erneut speichern.
	var first_bytes: PackedByteArray = FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH)
	var resaved: Dictionary = await _save_when_stable()
	_print_diagnostic("FP_SECOND_SAVE", resaved)
	_check(resaved.get("ok", false) and FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH) != first_bytes, "fortgesetzter Einsatz speichert erneut (%s)" % String(resaved.get("reason", "ok")))

	# 7. Regelprobe "Gegner in Sicht ohne Schuss". Im Spiel bleibt ein Erkennungspaar stehen, solange die Sichtlinie besteht
	# (_advance_detection_timers loescht nur bei verlorener Sicht); die Feuerpause beginnt dann nie. Testaufbau: ein Erkennungspaar
	# zwischen einem kampffaehigen Crewmitglied und der kampffaehigen Wache, im selben Bild geprueft und wieder entfernt.
	mission = _flow.get("_active_mission")
	sim = mission.get_node("SimulationRoot"); driver = mission.get_node("CombatLoopDriver"); controller = mission.get_node("TacticalController")
	guard = sim.get_unit_registry().get_unit(ENEMY_ID)
	var watcher_id := ""
	for uid: String in _crew_ids:
		var member: Node = sim.get_unit_registry().get_unit(uid)
		if is_instance_valid(member) and String(member.call("get_vital_state")) == "fit":
			watcher_id = uid
			break
	if _check(not watcher_id.is_empty() and is_instance_valid(guard) and String(guard.call("get_vital_state")) == "fit", "Testaufbau: kampffaehiges Crewmitglied und kampffaehige Wache fuer die Sichtprobe"):
		var probe_key := "%s:%s" % [watcher_id, ENEMY_ID]
		var detection: Dictionary = driver.get("_detection_progress")
		var had_key := detection.has(probe_key)
		detection[probe_key] = 0
		var sight_blocker: Dictionary = driver.call("get_checkpoint_fire_pause_blocker")
		var sight_refused: Dictionary = root.get_node("GlobalEscapeMenu").call("save_current_mission_slot")
		if not had_key: detection.erase(probe_key)
		_check(String(sight_blocker.reason) == "mission_fire_pause_required" and String(sight_blocker.detail) == "_detection_progress", "Gegner in Sicht ohne Schuss: keine Feuerpause (%s)" % sight_blocker)
		_check(not sight_refused.get("ok", false) and String(sight_refused.get("reason", "")) == "mission_fire_pause_required", "Spielmenue lehnt mit Gegner in Sicht ab (%s)" % String(sight_refused.get("reason", "ok")))
		_check(String(driver.call("get_checkpoint_fire_pause_blocker").reason).is_empty(), "nach der Probe ist die Feuerpause wieder erfuellt")

	# 8. Wache im echten Gefecht ausschalten, Rueckzug, Speichern in der Pause, Fortsetzen.
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	_check(controller.call("set_selected_fireteams_fire_rule", "free"), "Feuerfreigabe fuer den zweiten Angriff angenommen")
	if not _check(controller.call("issue_right_click_command_for_test", guard.global_position, "take", false), "zweiter Vormarsch auf die Wache geplant"): await _finish(); return
	if not _check(controller.call("execute_selected_fireteam_orders"), "GO fuer den zweiten Vormarsch angenommen"): await _finish(); return
	if not await _wait(func(): return not is_instance_valid(guard) or String(guard.call("get_vital_state")) != "fit", 300000, "Wache wird im Gefecht ausgeschaltet"):
		_print_diagnostic("FP_KILL_TIMEOUT", {})
		await _finish(); return
	_check(is_instance_valid(guard) and sim.get_unit_registry().get_unit(ENEMY_ID) == guard, "ausgeschaltete Wache bleibt im Register (%s)" % (guard.call("get_vital_state") if is_instance_valid(guard) else "freigegeben"))
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	controller.call("set_selected_fireteams_fire_rule", "hold")
	if controller.call("issue_right_click_command_for_test", landing_pos, "move", false): controller.call("execute_selected_fireteam_orders")
	var kill_save: Dictionary = await _save_in_pause("FP_KILL_SAVE")
	if not _check(kill_save.get("ok", false), "nach dem Abschuss ist Speichern in der Feuerpause moeglich (%s)" % String(kill_save.get("reason", "ok"))): await _finish(); return
	var kill_export: Dictionary = _saved_export.duplicate(true)
	var kill_tick: int = _saved_tick
	mission = _flow.get("_active_mission")
	var steps_before: Array = Array(mission.get_node("CombatLoopDriver").call("get_mission_scenario_runtime_gate_snapshot").get("completed_step_ids", []))
	print("GEFECHTS_FEUERPAUSE_STEPS_BEFORE ", steps_before)
	if _check(kill_export.get("ok", false), "Export des Kampfgedaechtnisses im Speicherbild nach dem Abschuss (%s)" % String(kill_export.get("reason", "ok"))):
		_require_populated(kill_export.memory, "Pause nach Abschuss", ["suppression", "last_contact", "last_contact_pair", "contacts", "acting_leads"])
	var kill_before := _actor_states(mission)
	var kill_memory := _memory_view(mission)
	print("GEFECHTS_FEUERPAUSE_KILL_BEFORE ", kill_memory)
	_check(String(kill_before[ENEMY_ID].vital) != "fit" and Dictionary(kill_memory.outcome.bounty_out).has(ENEMY_ID) and int(kill_memory.outcome.out_count) == 1, "gespeicherter Stand: Wache ausgeschaltet und genau einmal gezaehlt (%s)" % kill_memory.outcome)
	_check(Dictionary(kill_memory.outcome.kill_reported).has(ENEMY_ID), "gespeicherter Stand: Abschuss der Wache ist gemeldet")
	if not await _continue_from_file(false): await _finish(); return
	mission = _flow.get("_active_mission")
	var kill_after := _actor_states(mission)
	var kill_after_memory := _memory_view(mission)
	print("GEFECHTS_FEUERPAUSE_KILL_AFTER ", kill_after_memory)
	for id in kill_before:
		var a: Dictionary = kill_before[id]; var b: Dictionary = kill_after.get(id, {})
		_check(not b.is_empty() and Vector2(a.position).distance_to(Vector2(b.position)) < 0.1 and a.health == b.health and a.vital == b.vital, "nach dem Abschuss: Lage, Gesundheit und Zustand erhalten: %s (%s -> %s)" % [id, a.vital, b.get("vital")])
	_check(JSON.stringify(kill_memory.outcome, "", true) == JSON.stringify(kill_after_memory.outcome, "", true), "Kopfgeld, Abschussmeldung und Ausfaelle erhalten: %s -> %s" % [kill_memory.outcome, kill_after_memory.outcome])
	var kill_restored: Dictionary = mission.get_node("CombatLoopDriver").call("export_checkpoint_combat_memory")
	if _check(kill_restored.get("ok", false), "Export nach dem Fortsetzen nach dem Abschuss (%s)" % String(kill_restored.get("reason", "ok"))) and kill_export.get("ok", false):
		_compare_full_memory(kill_export.memory, kill_restored.memory, int(mission.get_node("SimulationRoot").get("tick_counter")) - kill_tick, "Pause nach Abschuss")
	_check_no_replayed_funk(mission, "Pause nach Abschuss")
	var live_sim: Node = mission.get_node("SimulationRoot")
	var settle_tick: int = int(live_sim.get("tick_counter")) + 120
	await _wait(func(): return int(live_sim.get("tick_counter")) >= settle_tick, 30000, "Testaufbau: zwei Sekunden Spielzeit nach dem Fortsetzen")
	var steps_after: Array = Array(mission.get_node("CombatLoopDriver").call("get_mission_scenario_runtime_gate_snapshot").get("completed_step_ids", []))
	print("GEFECHTS_FEUERPAUSE_STEPS_AFTER ", steps_after)
	var steps_sorted_before := steps_before.duplicate(); steps_sorted_before.sort()
	var steps_sorted_after := steps_after.duplicate(); steps_sorted_after.sort()
	_check(steps_sorted_before == steps_sorted_after, "abgeschlossene Auftragsschritte nach dem Fortsetzen und zwei Sekunden Spielzeit unveraendert (%s -> %s)" % [steps_before, steps_after])
	_check_no_replayed_funk(mission, "zwei Sekunden nach dem Fortsetzen")
	var later := _memory_view(mission)
	var later_guard: Dictionary = _actor_states(mission).get(ENEMY_ID, {})
	_check(int(later.outcome.out_count) == 1 and Dictionary(later.outcome.kill_reported).has(ENEMY_ID) and String(later_guard.get("vital", "fit")) != "fit", "nach dem Weiterlaufen: kein zweites Kopfgeld, kein wiederauferstandener Gegner (%s, %s)" % [later.outcome.out_count, later_guard.get("vital")])
	var kill_bytes: PackedByteArray = FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH)
	var kill_resaved: Dictionary = await _save_when_stable()
	_print_diagnostic("FP_KILL_RESAVE", kill_resaved)
	_check(kill_resaved.get("ok", false) and FileAccess.get_file_as_bytes(ACTIVE_STORE.DEFAULT_PATH) != kill_bytes, "nach dem Abschuss fortgesetzter Einsatz speichert erneut (%s)" % String(kill_resaved.get("reason", "ok")))
	await _finish()

var _saved_export: Dictionary = {}
var _saved_tick: int = -1

## Speichern ueber das Spielmenue, so oft wie ein Spieler es versuchen wuerde, bis die Feuerpause besteht (Grund und Detail gezaehlt).
## Bei checkpoint_pending_work wird gezaehlt, was in den Warteschlangen der Simulation steht (Art und Einheit), mit Takt des ersten und
## letzten Vorkommens. Bei Erfolg wird im selben Bild das Kampfgedaechtnis ueber die Exportmethode des Drivers festgehalten.
func _save_in_pause(label: String) -> Dictionary:
	var pause_reasons: Dictionary = {}
	var pending: Dictionary = {}
	var fire_pause_last_tick := -1
	var paused_save: Dictionary = {}
	_saved_export = {}
	_saved_tick = -1
	# Pruefgrenze in Spielzeit (Simulationsticks, 5 Minuten Spielzeit bei 60 Takten je Sekunde), nicht in Wanduhrzeit; die Wanduhr
	# ist nur ein grosszuegiges Sicherheitsnetz gegen Endlosschleifen (30 Minuten) und keine Pruefaussage.
	const PAUSE_WAIT_LIMIT_TICKS := 18000
	var safety_deadline_msec := Time.get_ticks_msec() + 1800000
	var start_mission: Node = _flow.get("_active_mission")
	var start_sim: Node = start_mission.get_node("SimulationRoot") if is_instance_valid(start_mission) else null
	var start_tick: int = int(start_sim.get("tick_counter")) if start_sim != null else 0
	while Time.get_ticks_msec() < safety_deadline_msec:
		var loop_mission: Node = _flow.get("_active_mission")
		var loop_sim: Node = loop_mission.get_node("SimulationRoot") if is_instance_valid(loop_mission) else null
		if loop_sim != null and int(loop_sim.get("tick_counter")) - start_tick > PAUSE_WAIT_LIMIT_TICKS: break
		paused_save = root.get_node("GlobalEscapeMenu").call("save_current_mission_slot")
		var mission: Node = _flow.get("_active_mission")
		var sim: Node = mission.get_node("SimulationRoot") if is_instance_valid(mission) else null
		if paused_save.get("ok", false):
			if sim != null:
				_saved_tick = int(sim.get("tick_counter"))
				_saved_export = mission.get_node("CombatLoopDriver").call("export_checkpoint_combat_memory")
			break
		var reason := String(paused_save.get("reason", ""))
		var key := "%s:%s" % [reason, String(paused_save.get("detail", ""))]
		pause_reasons[key] = int(pause_reasons.get(key, 0)) + 1
		var now_tick: int = int(sim.get("tick_counter")) if sim != null else -1
		if reason == "mission_fire_pause_required": fire_pause_last_tick = now_tick
		if reason == "checkpoint_pending_work" and sim != null:
			for entry in Array(sim.get("command_queue")): _note_pending(pending, "befehl " + _describe_pending(entry), now_tick)
			for entry in Array(sim.get("effects_queue")): _note_pending(pending, "wirkung " + _describe_pending(entry), now_tick)
			for facing_key in Dictionary(sim.get("_hex_facing_pending")).keys(): _note_pending(pending, "blickrichtung " + str(facing_key), now_tick)
		if not reason in PAUSE_WAIT_REASONS: break
		await create_timer(0.25).timeout
	print("GEFECHTS_FEUERPAUSE_REFUSALS ", label, " ", pause_reasons)
	print("GEFECHTS_FEUERPAUSE_PENDING ", label, " letzte Feuerpausen-Ablehnung bei Takt ", fire_pause_last_tick, ", gespeichert bei Takt ", _saved_tick, " ", pending)
	_print_diagnostic(label, paused_save)
	return paused_save

func _note_pending(pending: Dictionary, descriptor: String, tick: int) -> void:
	var entry: Dictionary = pending.get(descriptor, {"count": 0, "first_tick": tick, "last_tick": tick})
	entry.count = int(entry.count) + 1
	entry.last_tick = tick
	pending[descriptor] = entry

func _describe_pending(entry: Variant) -> String:
	var parts: Array = []
	for field in ["command_type", "source_command_type", "effect_type", "type", "kind", "unit_id", "target_unit_id"]:
		var value: Variant = null
		if entry is Dictionary: value = entry.get(field)
		elif entry is Object and field in entry: value = entry.get(field)
		if value != null and not str(value).is_empty(): parts.append("%s=%s" % [field, str(value)])
	if parts.is_empty(): return str(entry).left(120)
	return ",".join(parts)

## Vollvergleich des Kampfgedaechtnisses (Export des Drivers beim Speichern gegen Export nach dem Fortsetzen). Genau gleich bis auf
## Felder, die mit vergangenen Simulationstakten weiterlaufen (nur zulaessig, wenn seit dem Speichertakt Takte vergangen sind):
## - suppression.groups.*.value/gains/stability/threshold_factor: Abklingschritt je step_ticks (Wert sinkt, Gewinne werden verrechnet,
##   Bezugswerte des letzten Schritts werden neu gesetzt); value darf nicht steigen.
## - suppression.slots.*: Schrittzaehler je Einheit; darf nur wachsen.
## - enemy_decisions: wird bei jeder Gegnerauswertung neu geschrieben (Taktschritt-Protokoll, kein Spielerzustand).
## - ammo.magazines.entries.*.*.last: Takt der letzten Fortschreibung des Magazins (CombatAmmo schreibt ihn bei jeder Abfrage neu);
##   ohne laufendes Nachladen (Pausenbedingung) wirkungslos; darf nur wachsen. Der Magazininhalt (state) wird genau verglichen.
func _compare_full_memory(before: Dictionary, after: Dictionary, ticks_passed: int, label: String) -> void:
	var diffs: Array = []
	_diff_paths(before, after, "", diffs)
	var hard: Array = []
	var aged: Array = []
	for d: Dictionary in diffs:
		var path: String = d.path
		var age_ok := false
		if ticks_passed > 0:
			if path.begins_with("/suppression/groups/groups/") and (path.ends_with("/gains") or path.ends_with("/stability") or path.ends_with("/threshold_factor")): age_ok = true
			elif path.begins_with("/suppression/groups/groups/") and path.ends_with("/value") and d.has("a") and float(d.b) <= float(d.a): age_ok = true
			elif path.begins_with("/suppression/slots/") and d.has("a") and int(d.b) >= int(d.a): age_ok = true
			elif path.begins_with("/enemy_decisions"): age_ok = true
			elif path.begins_with("/ammo/magazines/entries/") and path.ends_with("/last") and d.has("a") and int(d.b) >= int(d.a): age_ok = true
		if age_ok: aged.append(path)
		else: hard.append(d)
	print("GEFECHTS_FEUERPAUSE_FULL_COMPARE ", label, " Takte seit Speichern ", ticks_passed, " Abweichungen ", hard, " Alterungsfelder ", aged)
	_check(hard.is_empty(), "%s: Kampfgedaechtnis vollstaendig gleich bis auf Alterungsfelder (%d Abweichungen, %d Alterungsfelder)" % [label, hard.size(), aged.size()])

func _diff_paths(a: Variant, b: Variant, path: String, out: Array) -> void:
	if a is Dictionary and b is Dictionary:
		var keys: Array = Dictionary(a).keys()
		for k in Dictionary(b).keys(): if not keys.has(k): keys.append(k)
		for k in keys:
			if not Dictionary(a).has(k) or not Dictionary(b).has(k):
				out.append({"path": path + "/" + str(k), "missing": "vorher" if not Dictionary(a).has(k) else "nachher"})
			else:
				_diff_paths(a[k], b[k], path + "/" + str(k), out)
		return
	if a is Array and b is Array:
		if Array(a).size() != Array(b).size():
			out.append({"path": path, "a": a.size(), "b": b.size()})
			return
		for i in Array(a).size(): _diff_paths(a[i], b[i], "%s/%d" % [path, i], out)
		return
	var numeric := [TYPE_INT, TYPE_FLOAT]
	if typeof(a) in numeric and typeof(b) in numeric:
		if absf(float(a) - float(b)) > 0.000001: out.append({"path": path, "a": a, "b": b})
		return
	if typeof(a) != typeof(b) or a != b: out.append({"path": path, "a": a, "b": b})

## Pflichtteile, die vor dem Speichern belegt sein muessen, damit der Vollvergleich etwas beweist.
func _require_populated(memory: Dictionary, label: String, names: Array) -> void:
	var checks := {
		"suppression": not Dictionary(Dictionary(Dictionary(memory.get("suppression", {})).get("groups", {})).get("groups", {})).is_empty(),
		"last_contact": not Dictionary(memory.get("last_contact", {})).is_empty(),
		"last_contact_pair": not Dictionary(memory.get("last_contact_pair", {})).is_empty(),
		"funk_last_attacker": not Dictionary(memory.get("funk_last_attacker", {})).is_empty(),
		"enemy_decisions": not Dictionary(memory.get("enemy_decisions", {})).is_empty(),
		"slot2": not Dictionary(Dictionary(memory.get("outcome", {})).get("slot2", {})).is_empty(),
		"contacts": not Dictionary(Dictionary(memory.get("contacts", {})).get("entries", {})).is_empty(),
		# FUEHRUNG_NACHFOLGE_KAMPAGNE_2026_12_05: Im Kampagneneinsatz blieb die Truppvertretung leer; leer = leer bewies nichts.
		"acting_leads": not Dictionary(Dictionary(memory.get("outcome", {})).get("acting_leads", {})).is_empty(),
	}
	for name: String in names:
		_check(bool(checks.get(name, false)), "%s: vor dem Speichern belegt: %s" % [label, name])
	print("GEFECHTS_FEUERPAUSE_POPULATED ", label, " ", checks)

## Funkzaehler des neuen Bandes nach dem Fortsetzen: kein wiederholter Ausfall- oder Abschussspruch.
func _check_no_replayed_funk(mission: Node, label: String) -> void:
	var controller: Node = mission.get_node("TacticalController")
	var band: Variant = controller.call("get_funk_band_lines") if controller.has_method("get_funk_band_lines") else null
	var counters: Dictionary = Dictionary(band.get("_counters")) if band != null else {}
	var replayed: Array = counters.keys().filter(func(k): return String(k).ends_with("|liegt") or String(k).ends_with("|kamerad_faellt") or String(k).ends_with("|gegner_erledigt"))
	print("GEFECHTS_FEUERPAUSE_FUNK ", label, " ", counters)
	_check(band != null and replayed.is_empty(), "%s: nach dem Fortsetzen kein wiederholter Funkspruch zu Ausfall oder Abschuss (%s)" % [label, replayed])

## Vergleichbare Sicht auf das Kampfgedaechtnis ueber lesende Methoden der Besitzer (Altersangaben des Kontaktspeichers ausgenommen).
func _memory_view(mission: Node) -> Dictionary:
	var driver: Node = mission.get_node("CombatLoopDriver")
	var sim: Node = mission.get_node("SimulationRoot")
	var ammo := {}
	var shots := {}
	var tracker: Variant = driver.get("_ammo_state")
	for actor in sim.get_unit_registry().get_all_units():
		var uid := String(actor.call("get_unit_id"))
		ammo[uid] = driver.call("get_unit_ammo_status", uid)
		var weapon := String(driver.call("_ammo_weapon_id", actor))
		shots[uid] = int(tracker.call("shots_fired", uid, weapon)) if tracker != null else 0
	var contacts: Array = []
	for entry: Dictionary in Array(driver.call("get_contact_snapshot")):
		contacts.append({"fireteam_id":entry.get("fireteam_id"), "unit_id":entry.get("unit_id"), "detection_state":entry.get("detection_state"), "last_known_position":entry.get("last_known_position"), "last_seen_tick":entry.get("last_seen_tick")})
	var overwatch: Variant = driver.get("_overwatch_controller")
	return {"ammo":ammo, "shots":shots, "mission_ammo":sim.call("get_mission_ammo_snapshot"), "contacts":contacts,
		"fire_sequence":int(driver.get("_next_fire_event_sequence")), "last_shot":driver.get("_last_shot_tick"),
		"reposition":Dictionary(driver.get("_enemy_reposition_ready_at_tick")).duplicate(),
		"overwatch":[Dictionary(overwatch.get("_member_ready_tick_by_unit_id")).duplicate(), Dictionary(overwatch.get("_normal_fire_ready_tick_by_unit_id")).duplicate()] if overwatch != null else [],
		"outcome":{"casualty":driver.call("export_casualty_state"), "bounty_out":Dictionary(driver.get("_bounty_out")).duplicate(), "out_count":int(driver.call("get_enemies_out_of_action_count")),
			"settled":int(driver.call("get_bounty_settled_count")), "kill_reported":Dictionary(driver.get("_funk_enemy_kill_reported")).duplicate(),
			"slot2":Dictionary(driver.get("_ammo_slot2_ids")).duplicate(), "detection":Dictionary(driver.get("_detection_progress")).duplicate()}}

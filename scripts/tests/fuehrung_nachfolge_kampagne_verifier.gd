extends "res://scripts/tests/gefechts_save_fortsetzen_verifier.gd"
## FUEHRUNG_NACHFOLGE_KAMPAGNE_2026_12_05: Truppfuehrung und Nachfolge im echten Kampagneneinsatz (outpost_recovery).
## Ablauf: neue Kampagne -> Abflug, Sprung, Landung -> Crew abgesetzt und im Register -> jeder Trupp mit Fuehrer-Kennzeichen steht in
## Original- und Vertretungsliste des Gefechtstreibers -> Fuehrungsbonus liegt an -> Ausfall des Fuehrers ueber die Effektwarteschlange
## der Simulation -> ein kampffaehiges Mitglied uebernimmt ("ACTING LEAD"), der Bonus geht vom Vertreter aus.
## Testaufbau (kein Pruefgegenstand): wie gefechts_save_fortsetzen_verifier (Vorgaenger ueber Kampagnenbefehle, Landestelle ueber die
## echte Landepruefung). Der Ausfall entsteht durch einen Schadenseffekt der Wache in der Warteschlange der Simulation; Fuehrung, Bonus und
## Nachfolge werden nicht am Treiber gesetzt, nur gelesen.
## Nur mit Wegwerfprofil (review2_isolated_user_guard): APPDATA unter %TEMP%/sb_*, SB_REVIEW2_USER_DIR gesetzt.

func _run() -> void:
	if not ISO.verdict_from_environment().get("ok", false):
		printerr("FUEHRUNG_NACHFOLGE isolated throwaway profile required: ", ISO.verdict_from_environment())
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
	if not _check(_screen.call("request_operation", "accept_job", {"job_id":"outpost_recovery", "request_id":"fuehrung:accept"}).get("ok", false), "Aussenposten-Auftrag regulaer angenommen"): await _finish(); return
	if not _check(_screen.call("request_operation", "select_destination", {"location_id":"trade_outpost", "job_id":"outpost_recovery", "request_id":"fuehrung:dest"}).get("ok", false), "Ziel Handelsaussenposten gewaehlt"): await _finish(); return
	if not await _launch_and_land("outpost_recovery", OUTPOST_MAP): await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var sim: Node = mission.get_node("SimulationRoot")
	var driver: Node = mission.get_node("CombatLoopDriver")
	var registry: Node = sim.get_unit_registry()
	var guard: Node = registry.get_unit(ENEMY_ID)
	if not _check(is_instance_valid(guard), "echter Gegner steht im Register"): await _finish(); return

	# 1. Crew abgesetzt und im Register, Gefechtstakt hinter der Anlaufzeit (erst dann laeuft die Fuehrung im Takt).
	var crew_in_registry := func() -> bool:
		for uid: String in _crew_ids:
			if registry.get_unit(uid) == null: return false
		return true
	if not await _wait(func(): return crew_in_registry.call() and int(driver.get("_current_tick")) > int(driver.get("_combat_startup_grace_ticks")) + 10, 120000, "Crew abgesetzt, Gefechtstakt laeuft"):
		await _finish(); return

	# 2. Erwartete Fuehrung aus den Kennzeichen der registrierten Crew (Testaufbau: die Kampagne gibt dem Trupp einen Fuehrer).
	var teams := {}
	var leads := {}
	for actor in registry.get_all_units():
		if not is_instance_valid(actor) or String(actor.call("get_team_id")) != "team_alpha": continue
		var ft: String = String(actor.call("get_fireteam_id"))
		if ft.is_empty(): continue
		if not teams.has(ft): teams[ft] = []
		teams[ft].append(String(actor.call("get_unit_id")))
		if bool(actor.get("is_fireteam_lead")): leads[ft] = String(actor.call("get_unit_id"))
	var originals: Dictionary = driver.get("_fireteam_original_leads")
	var acting: Dictionary = driver.get("_fireteam_acting_leads")
	var members: Dictionary = driver.get("_fireteam_members")
	print("FUEHRUNG_NACHFOLGE_START teams=", teams, " leads=", leads, " originals=", originals, " acting=", acting, " members=", members)
	if not _check(leads.has(_team_id), "Testaufbau: Trupp %s hat in der Crew einen Fuehrer mit Kennzeichen (%s)" % [_team_id, leads]): await _finish(); return
	for ft: String in leads:
		_check(String(originals.get(ft, "")) == leads[ft], "Trupp %s steht nach dem Absetzen in der Originalliste mit seinem Fuehrer (%s)" % [ft, originals])
		_check(String(acting.get(ft, "")) == leads[ft], "Trupp %s wird nach dem Absetzen von seinem Fuehrer gefuehrt (%s)" % [ft, acting])
		var listed: Array = Array(members.get(ft, [])).duplicate(); listed.sort()
		var expected: Array = Array(teams[ft]).duplicate(); expected.sort()
		_check(listed == expected, "Mitgliederliste von %s deckt die abgesetzte Crew (%s, erwartet %s)" % [ft, listed, expected])

	# 3. Fuehrungsbonus der Mitglieder.
	var lead_id: String = leads[_team_id]
	var lead: Node = registry.get_unit(lead_id)
	var factor: float = float(driver.get_script().get_script_constant_map().get("LEADERSHIP_BONUS_FACTOR", 0.0))
	var lead_bonus: float = float(lead.call("get_leadership_skill")) * factor
	if not _check(lead_bonus > 0.0, "Testaufbau: Fuehrer %s hat einen Fuehrungswert (%s x %s)" % [lead_id, lead.call("get_leadership_skill"), factor]): await _finish(); return
	var others: Array = Array(teams[_team_id]).filter(func(uid): return uid != lead_id)
	if not _check(others.size() >= 1, "Testaufbau: Trupp hat neben dem Fuehrer mindestens ein Mitglied (%s)" % [others]): await _finish(); return
	for uid: String in others:
		var bonus: float = float(registry.get_unit(uid).call("get_leadership_bonus"))
		_check(is_equal_approx(bonus, lead_bonus), "Mitglied %s traegt den Fuehrungsbonus des Fuehrers (%s, erwartet %s)" % [uid, bonus, lead_bonus])
	_check(is_zero_approx(float(lead.call("get_leadership_bonus"))), "Fuehrer selbst traegt keinen Bonus")

	# 4. Ausfall des Fuehrers ueber die Effektwarteschlange der Simulation (Treffer der Wache), dann Nachfolge im Takt.
	var events: Array = []
	var watch_events := func() -> void:
		var text: String = String(driver.get("_last_event_text"))
		if not events.has(text): events.append(text)
	physics_frame.connect(watch_events)
	var resolutions: Array = []
	var on_resolved := func(snapshot: Dictionary) -> void:
		if String(snapshot.get("unit_id", snapshot.get("target_unit_id", ""))) == lead_id: resolutions.append(snapshot)
	if sim.has_signal("damage_effect_resolved"): sim.connect("damage_effect_resolved", on_resolved)
	# Schaden weit ueber der Gesundheit: Ruestung und Deckung mindern den Treffer (damage_multiplier), der Fuehrer soll sicher ausfallen.
	var heavy: int = maxi(int(lead.call("get_max_health_points")), int(lead.call("get_health"))) * 4
	sim.call("enqueue_effect", {"effect_type":"damage", "unit_id":lead_id, "attacker_unit_id":ENEMY_ID, "attacker_team_id":String(guard.call("get_team_id")), "damage":heavy, "hit_chance":1.0, "roll_override":0.0})
	var downed: bool = await _wait(func(): return String(lead.call("get_vital_state")) != "fit", 30000, "Fuehrer faellt durch den Treffer aus")
	if sim.has_signal("damage_effect_resolved"): sim.disconnect("damage_effect_resolved", on_resolved)
	print("FUEHRUNG_NACHFOLGE_HIT health=", lead.call("get_health"), " vital=", lead.call("get_vital_state"), " resolutions=", str(resolutions).left(600))
	var took_over: bool = downed and await _wait(func(): return not String(Dictionary(driver.get("_fireteam_acting_leads")).get(_team_id, lead_id)) in ["", lead_id], 30000, "ein Vertreter uebernimmt den Trupp")
	var settle_tick: int = int(sim.get("tick_counter")) + 5
	await _wait(func(): return int(sim.get("tick_counter")) >= settle_tick, 10000, "Testaufbau: fuenf Takte nach der Uebernahme")
	physics_frame.disconnect(watch_events)
	acting = driver.get("_fireteam_acting_leads")
	originals = driver.get("_fireteam_original_leads")
	var successor: String = String(acting.get(_team_id, ""))
	print("FUEHRUNG_NACHFOLGE_AFTER lead=", lead_id, " vital=", lead.call("get_vital_state"), " acting=", acting, " originals=", originals, " events=", events)
	if not took_over: await _finish(); return
	var successor_unit: Node = registry.get_unit(successor)
	_check(others.has(successor) and is_instance_valid(successor_unit) and String(successor_unit.call("get_vital_state")) == "fit", "Vertreter %s ist ein kampffaehiges Mitglied des Trupps" % successor)
	_check(String(originals.get(_team_id, "")) == lead_id, "Originalliste behaelt den ausgefallenen Fuehrer (fuer LEAD BACK)")
	_check(events.has("%s ACTING LEAD" % successor), "Ereignistext meldet die Uebernahme (%s)" % [events])
	var successor_bonus: float = float(successor_unit.call("get_leadership_skill")) * factor
	for uid: String in others:
		if uid == successor: continue
		var member: Node = registry.get_unit(uid)
		if String(member.call("get_vital_state")) != "fit": continue
		_check(is_equal_approx(float(member.call("get_leadership_bonus")), successor_bonus), "Mitglied %s traegt den Bonus des Vertreters (%s, erwartet %s)" % [uid, member.call("get_leadership_bonus"), successor_bonus])
	_check(is_zero_approx(float(successor_unit.call("get_leadership_bonus"))), "Vertreter selbst traegt keinen Bonus")
	await _finish()

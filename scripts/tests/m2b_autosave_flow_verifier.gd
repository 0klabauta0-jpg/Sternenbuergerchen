extends "res://scripts/tests/pilot_stays_aboard_20261127_verifier.gd"
## RF-M2b (30.11.2026): Der zeitgesteuerte Einsatz-Autosave des Kampagnenflusses beachtet Schalter und Abstand.
## Echte Erstlandung, dann wird der Takt ueber vorgestellte Zeit (_active_autosave_next_msec) statt Echtzeit-Warten getrieben.
## Aus => kein zeitgesteuerter Einsatz-Autosave; Wiedereinschalten => naechster Autosave ein volles Intervall spaeter; Abstand wirkt;
## das Einstellungsmenue gibt beim Anwenden den Stand an den laufenden Fluss weiter. Ereignisbasierte Speicherungen bleiben unberuehrt
## (Heim-Checkpoint: Metadaten campaign_checkpoint_result werden hier nicht bewertet). Schlusszeile: M2B_AUTOSAVE_FLOW passed=N failed=M

const SETTINGS_PATH := "user://sb_m2b_flow_settings.cfg"

func _snap() -> Dictionary:
	return _flow.call("get_autosave_settings_snapshot")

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

	# Standard: an, 5 Minuten (die Einstellungsdatei des isolierten Profils ist leer)
	var s0: Dictionary = _snap()
	_check(bool(s0.enabled) and int(s0.interval_msec) == 300000, "Start: an, 300000 ms (%s)" % str(s0))

	# 1. Aus: kein zeitgesteuerter Autosave, auch wenn der Termin laengst vorbei ist
	_flow.call("apply_autosave_settings", {"autosave_enabled": false})
	_flow.remove_meta("campaign_active_autosave_result") if _flow.has_meta("campaign_active_autosave_result") else null
	_flow.set("_active_autosave_next_msec", 1)
	await create_timer(1.5).timeout
	_check(not _flow.has_meta("campaign_active_autosave_result"), "Aus: kein Autosave trotz abgelaufenem Termin")
	_check(int(_flow.get("_active_autosave_next_msec")) == 0, "Aus: Takt steht still (kein Termin)")
	_check(is_instance_valid(_flow.get("_active_mission")), "Einsatz laeuft weiter")

	# 2. Wiedereinschalten mit 2 Minuten: Termin ein volles Intervall spaeter, noch kein Autosave
	_flow.call("apply_autosave_settings", {"autosave_enabled": true, "autosave_interval_minutes": 2})
	check_snapshot_after_rearm()
	var armed_at := Time.get_ticks_msec()
	await create_timer(1.5).timeout
	var next_msec: int = int(_flow.get("_active_autosave_next_msec"))
	_check(next_msec >= armed_at + 120000 and next_msec <= Time.get_ticks_msec() + 120000, "Wiedereingeschaltet: Termin = jetzt + 120000 ms (%d)" % (next_msec - armed_at))
	_check(not _flow.has_meta("campaign_active_autosave_result"), "Wiedereingeschaltet: noch kein Autosave vor Ablauf des Intervalls")

	# 3. Termin faellig: der echte Autosave laeuft, der naechste Termin folgt im eingestellten Abstand
	var due := Time.get_ticks_msec() - 1
	_flow.set("_active_autosave_next_msec", due)
	var got := await _wait(func(): return _flow.has_meta("campaign_active_autosave_result"), 30000, "Autosave nach vorgestelltem Termin")
	if got:
		var result: Dictionary = _flow.get_meta("campaign_active_autosave_result")
		var after: int = int(_flow.get("_active_autosave_next_msec"))
		var expected: int = 120000 if bool(result.get("ok", false)) else 30000
		_check(after >= Time.get_ticks_msec() + expected - 30000 and after <= Time.get_ticks_msec() + expected, "Folgetermin: %d ms (ok=%s, Abstand %d)" % [after - Time.get_ticks_msec(), str(result.get("ok", false)), expected])
		_check(FileAccess.file_exists("user://campaigns/introduction/active_checkpoint_v1.json") or not bool(result.get("ok", false)), "bei Erfolg liegt die aktive Datei vor")

	# 4. Das Einstellungsmenue gibt den Stand beim Anwenden an den Fluss weiter
	var menu: Node = root.get_node("GlobalEscapeMenu")
	menu.set_test_mode(true)
	menu.set_settings_path_for_tests(SETTINGS_PATH)
	menu.open_settings()
	await process_frame
	var box := menu.find_child("AutosaveEnabledCheckBox", true, false) as CheckBox
	var option := menu.find_child("AutosaveIntervalOption", true, false) as OptionButton
	if _check(box != null and option != null, "Menue hat die Bedienelemente"):
		box.button_pressed = false
		option.select(2); option.item_selected.emit(2)
		menu.apply_settings_from_overlay()
		var s1: Dictionary = _snap()
		_check(not bool(s1.enabled) and int(s1.interval_msec) == 600000 and int(s1.next_msec) == 0, "Anwenden im Menue: Fluss ist aus, 600000 ms, Takt zurueckgesetzt (%s)" % str(s1))
		box.button_pressed = true
		menu.apply_settings_from_overlay()
		var s2: Dictionary = _snap()
		_check(bool(s2.enabled) and int(s2.interval_msec) == 600000, "Wieder an: 10 Minuten")
	menu.set_settings_path_for_tests("user://sternenbuergerchen_settings.cfg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH)) if FileAccess.file_exists(SETTINGS_PATH) else null
	await _end()

func check_snapshot_after_rearm() -> void:
	var s: Dictionary = _snap()
	_check(bool(s.enabled) and int(s.interval_msec) == 120000, "Einschalten: an, 120000 ms (%s)" % str(s))

func _end() -> void:
	print("M2B_AUTOSAVE_FLOW passed=%d failed=%d" % [_passed, _failed])
	await _finish()

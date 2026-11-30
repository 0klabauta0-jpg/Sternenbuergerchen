extends "res://scripts/tests/pilot_stays_aboard_20261127_verifier.gd"
## RF-M2 (30.11.2026): Profil des aktiven Autosaves im vollstaendigen Spielpfad (echte Erstlandung, Pilot an Bord, Trupp draussen).
## Misst den echten Aufruf campaign_start.save_active_checkpoint (derselbe wie in meta_layer_flow._process nach Ablauf des Timers) mehrfach
## sowie die Teilzeiten (Capture, Normalisierung, JSON-Rundlauf, Welt-/Szenenvalidierung, Schreiben). Danach: Schreibfehler laesst den letzten
## gueltigen Stand lesbar; Fortsetzen ueber frische Szene nach dem Autosave.
## Schlusszeile: M2_AUTOSAVE passed=N failed=M ; Zahlenzeilen: M2_STAT <name> ...

const ACTIVE_PATH := "user://campaigns/introduction/active_checkpoint_v1.json"
const REPEATS := 5

func _stat(label: String, values: Array) -> void:
	var sorted: Array = values.duplicate()
	sorted.sort()
	if sorted.is_empty(): return
	print("M2_STAT %s median_ms=%.2f max_ms=%.2f min_ms=%.2f n=%d" % [label, float(sorted[sorted.size() / 2]) / 1000.0, float(sorted[-1]) / 1000.0, float(sorted[0]) / 1000.0, sorted.size()])

func _wait_capture(capture: Variant) -> Dictionary:
	var captured: Dictionary = capture.capture_components(_flow, _runtime)
	var deadline := Time.get_ticks_msec() + 30000
	while not captured.get("ok", false) and Time.get_ticks_msec() < deadline and String(captured.get("reason", "")) in ["checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup", "mission_lifecycle_busy", "mission_movement_pending", "transport_transition_pending"]:
		await create_timer(0.1).timeout
		captured = capture.capture_components(_flow, _runtime)
	return captured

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
	var capture = load("res://scripts/mission/campaign_active_mission_capture.gd")
	var captured: Dictionary = await _wait_capture(capture)
	if not _check(captured.get("ok", false), "Erfassen klappt (%s)" % str(captured.get("reason", ""))): await _end(); return
	await create_timer(2.0).timeout

	var cfg = _flow.get("_campaign_start")
	var normalizer = load("res://scripts/mission/campaign_active_json_normalizer.gd")
	var validator = load("res://scripts/mission/campaign_active_checkpoint_validation.gd")
	var world_pf = load("res://scripts/mission/campaign_active_restore_preflight.gd")
	var scene_pf = load("res://scripts/mission/campaign_active_scene_preflight.gd")
	var home_store = load("res://scripts/meta/campaign_checkpoint_store.gd")
	# Lesebereich der Heimdatei: identisch ⇒ einmal lesen; geaenderte Datei ⇒ neu lesen; nach dem Bereich ⇒ immer lesen
	var memo_path := "user://campaigns/introduction/m2_memo_copy.json"
	var home_text := FileAccess.get_file_as_string(home_store.DEFAULT_PATH)
	var wf := FileAccess.open(memo_path, FileAccess.WRITE); wf.store_string(home_text); wf.close()
	var base_loads: int = int(home_store.get("real_loads"))
	home_store.begin_read_scope()
	var m1: Dictionary = home_store.load_checkpoint(memo_path)
	var m2: Dictionary = home_store.load_checkpoint(memo_path)
	_check(int(home_store.get("real_loads")) - base_loads == 1 and m1.get("ok", false) == m2.get("ok", true), "Lesebereich: zweiter Zugriff auf identische Datei liest nicht erneut")
	if m1.get("ok", false):
		m2.payload["roster"] = []
		_check(not Array(home_store.load_checkpoint(memo_path).payload.get("roster", [])).is_empty(), "Lesebereich: Aenderung an der Kopie schlaegt nicht auf den Merker durch")
	wf = FileAccess.open(memo_path, FileAccess.WRITE); wf.store_string(home_text + " "); wf.close()
	var before_change: int = int(home_store.get("real_loads"))
	home_store.load_checkpoint(memo_path)
	_check(int(home_store.get("real_loads")) - before_change == 1, "Lesebereich: geaenderte Datei wird neu gelesen")
	home_store.end_read_scope()
	var after_scope: int = int(home_store.get("real_loads"))
	home_store.load_checkpoint(memo_path); home_store.load_checkpoint(memo_path)
	_check(int(home_store.get("real_loads")) - after_scope == 2, "ausserhalb des Bereichs wird jedes Mal gelesen")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(memo_path))
	var t_total: Array = []; var t_capture: Array = []; var t_norm: Array = []; var t_wire: Array = []
	var t_world: Array = []; var t_scene: Array = []; var t_scene_validate: Array = []; var t_homeload: Array = []; var t_sha: Array = []
	var t_stringify: Array = []; var t_write: Array = []
	var reads_total: Array = []
	var last_result: Dictionary = {}
	for i in REPEATS:
		captured = await _wait_capture(capture)
		if not _check(captured.get("ok", false), "Erfassen vor Messung %d" % i): await _end(); return
		# Teilzeiten (einzeln, in der Reihenfolge des echten Pfads)
		var u := Time.get_ticks_usec()
		var cap2: Dictionary = capture.capture_components(_flow, _runtime)
		t_capture.append(Time.get_ticks_usec() - u)
		if not cap2.get("ok", false): continue
		u = Time.get_ticks_usec()
		var norm: Dictionary = normalizer.normalize(cap2.components)
		t_norm.append(Time.get_ticks_usec() - u)
		var payload := {"schema": "campaign_active_checkpoint.v1", "components": norm.value}
		u = Time.get_ticks_usec()
		var text := JSON.stringify(payload, "", true, true)
		t_stringify.append(Time.get_ticks_usec() - u)
		u = Time.get_ticks_usec()
		var wire: Variant = JSON.parse_string(text)
		t_wire.append(Time.get_ticks_usec() - u)
		u = Time.get_ticks_usec()
		var world: Dictionary = world_pf.prepare(wire.components, _runtime)
		t_world.append(Time.get_ticks_usec() - u)
		if world.get("ok", false): world.root.free()
		u = Time.get_ticks_usec()
		var sc: Dictionary = scene_pf.prepare(_flow.get("_active_mission"), wire.components)
		t_scene.append(Time.get_ticks_usec() - u)
		u = Time.get_ticks_usec()
		if sc.get("ok", false): scene_pf.validate(sc)
		t_scene_validate.append(Time.get_ticks_usec() - u)
		u = Time.get_ticks_usec()
		home_store.load_checkpoint()
		t_homeload.append(Time.get_ticks_usec() - u)
		u = Time.get_ticks_usec()
		FileAccess.get_sha256(home_store.DEFAULT_PATH)
		t_sha.append(Time.get_ticks_usec() - u)
		u = Time.get_ticks_usec()
		var f := FileAccess.open("user://campaigns/introduction/m2_probe_write.tmp", FileAccess.WRITE)
		f.store_string(JSON.stringify(payload, "\t", true, true)); f.flush(); f.close()
		t_write.append(Time.get_ticks_usec() - u)
		# Echter Gesamtaufruf
		if home_store.get("real_loads") != null: home_store.set("real_loads", 0)
		u = Time.get_ticks_usec()
		last_result = cfg.call("save_active_checkpoint", _flow, _runtime)
		t_total.append(Time.get_ticks_usec() - u)
		if home_store.get("real_loads") != null: reads_total.append(int(home_store.get("real_loads")))
		_check(last_result.get("ok", false), "echter Autosave %d ok (%s)" % [i, str(last_result)])
	_stat("TOTAL_save_active_checkpoint", t_total); _stat("capture", t_capture); _stat("normalize", t_norm); _stat("stringify", t_stringify)
	_stat("json_parse_roundtrip", t_wire); _stat("world_preflight", t_world); _stat("scene_prepare", t_scene); _stat("scene_validate", t_scene_validate)
	_stat("home_load_checkpoint_single", t_homeload); _stat("home_sha256_single", t_sha); _stat("write_flush", t_write)
	if not reads_total.is_empty(): print("M2_STAT home_load_checkpoint_calls_per_save=%s" % str(reads_total))
	print("M2_STAT active_file_bytes=%d" % FileAccess.get_file_as_bytes(ACTIVE_PATH).size())
	print("M2_STAT home_file_bytes=%d" % FileAccess.get_file_as_bytes(home_store.DEFAULT_PATH).size())
	var saved_text := FileAccess.get_file_as_string(ACTIVE_PATH)

	# Schreibfehler: letzter gueltiger Stand bleibt unveraendert und ladbar
	var store = load("res://scripts/meta/campaign_active_checkpoint_store.gd")
	var before_sha := FileAccess.get_sha256(ACTIVE_PATH)
	var payload2: Dictionary = JSON.parse_string(saved_text)
	var live_validator := func(value: Dictionary) -> Dictionary: return validator.validate_live(value, _flow, _runtime)
	var blocked := "user://campaigns/introduction/m2_blocked.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(blocked) + ".tmp")  # Verzeichnis an Stelle der Tmp-Datei
	var fail: Dictionary = store.save_checkpoint(payload2, live_validator, blocked)
	_check(not fail.get("ok", true), "Schreibfehler (Tmp-Ziel nicht oeffnbar) wird gemeldet (%s)" % str(fail.get("reason", "")))
	_check(FileAccess.get_sha256(ACTIVE_PATH) == before_sha, "letzter gueltiger aktiver Stand bleibt unveraendert")
	var reloaded: Dictionary = store.load_checkpoint(live_validator)
	_check(reloaded.get("ok", false), "letzter gueltiger Stand bleibt lesbar und gueltig (%s)" % str(reloaded.get("reason", "")))
	# Ersetzen scheitert: Zielpfad ist ein Verzeichnis
	var dir_target := "user://campaigns/introduction/m2_dirtarget.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_target))
	fail = store.save_checkpoint(payload2, live_validator, dir_target)
	_check(not fail.get("ok", true), "Schreibfehler (Ersetzen scheitert) wird gemeldet (%s)" % str(fail.get("reason", "")))
	_check(FileAccess.get_sha256(ACTIVE_PATH) == before_sha, "aktiver Stand nach zweitem Schreibfehler unveraendert")

	# Fortsetzen ueber frische Szene nach dem echten Autosave
	_flow.queue_free()
	await process_frame
	START.request_start(self, "campaign", "continue")
	_flow = FLOW.instantiate(); root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _wait(func(): return bool(_flow.get_meta("campaign_active_restore_complete", false)) or _flow.has_meta("campaign_active_restore_error"), 60000, "Wiederherstellung kommt zu einer Entscheidung"): await _end(); return
	_check(bool(_flow.get_meta("campaign_active_restore_complete", false)) and is_instance_valid(_flow.get("_active_mission")), "Fortsetzen nach Autosave stellt den Einsatz wieder her (%s)" % str(_flow.get_meta("campaign_active_restore_error", {})))
	if is_instance_valid(_flow.get("_active_mission")):
		var rc: Node = _flow.get("_active_mission").get_node("TacticalController")
		_check(rc.get("_embarked_unit_ids").has(_pilot_id) and not rc.get("_deployed_unit_ids").has(_pilot_id), "Pilot nach dem Fortsetzen an Bord")
		for id: String in _crew_ids:
			if id != _pilot_id: _check(rc.get("_deployed_unit_ids").has(id), "Besatzung %s nach dem Fortsetzen draussen" % id)
	await _end()

func _end() -> void:
	print("M2_AUTOSAVE passed=%d failed=%d" % [_passed, _failed])
	await _finish()

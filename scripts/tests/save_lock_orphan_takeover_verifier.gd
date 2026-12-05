extends SceneTree
## SP2/KE2 (docs/tasks/SPERREN_VERWAIST_UEBERNEHMEN_2026_12_05.md, Vertrag docs/dev/save_lock_contract.md):
## Verwaiste Speichersperren werden uebernommen, Sperren lebender fremder Instanzen nie.
## Echte Zweitprozesse (save_lock_holder_child.gd) halten Kampagnen-, Kader- und Schreibsperren; "Absturz" ist OS.kill.
## Nur im Wegwerfprofil: APPDATA unter %TEMP%\sb_*, SB_REVIEW2_USER_DIR = daraus folgender user://-Ordner.

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ROSTER = preload("res://scripts/meta/player_roster_store.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const SAVE_LOCK_PATH := "res://scripts/core/save_lock.gd"
const CHILD := "res://scripts/tests/save_lock_holder_child.gd"
const START = preload("res://scripts/meta/campaign_start_configuration.gd")
const MENU: PackedScene = preload("res://scenes/ui/main_menu.tscn")

var _passed := 0
var _failed := 0
var _tag := ""
var _save_lock: Script = null

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String, detail: Variant = "") -> bool:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label, " ", str(detail))
	return ok

func _valid(value: Dictionary) -> Dictionary:
	return {"ok": value.get("schema") == "save_lock_test"}

func _base(name: String) -> String:
	return "user://campaigns/save_lock_%s_%s" % [_tag, name]

func _spawn(mode: String, base: String) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
	return OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", CHILD, "--", mode, base.get_file()]))

func _wait_ready(pid: int, base: String, mode: String) -> bool:
	var deadline := Time.get_ticks_msec() + 60000
	while pid > 0 and OS.is_process_running(pid) and not FileAccess.file_exists(base.path_join("ready-" + mode)) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	return FileAccess.file_exists(base.path_join("ready-" + mode))

func _kill(pid: int) -> bool:
	if pid <= 0:
		return false
	OS.kill(pid)
	var deadline := Time.get_ticks_msec() + 15000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	# Das Betriebssystem schliesst die Griffe beim Prozessende; kurze Reserve fuer den Abbau.
	await create_timer(0.3).timeout
	return not OS.is_process_running(pid)

func _write_plain(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _leftovers(path: String) -> PackedStringArray:
	var result := PackedStringArray()
	for name in DirAccess.get_files_at(ProjectSettings.globalize_path(path.get_base_dir())):
		if name.begins_with(path.get_file() + ".tmp-"):
			result.append(name)
	return result

func _stale_dirs(directory: String) -> PackedStringArray:
	var result := PackedStringArray()
	for name in DirAccess.get_directories_at(ProjectSettings.globalize_path(directory)):
		if name.contains(".stale-"):
			result.append(name)
	return result

func _lock_dir(base: String) -> String:
	return ProjectSettings.globalize_path(base).path_join(".campaign-checkpoint.lock")

func _run() -> void:
	if not GUARD.verdict_from_environment().ok:
		print("SAVE_LOCK_ORPHAN refused: needs a throwaway profile (SB_REVIEW2_USER_DIR)")
		quit(2)
		return
	_tag = "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if ResourceLoader.exists(SAVE_LOCK_PATH):
		_save_lock = load(SAVE_LOCK_PATH)
	_check(_save_lock != null, "gemeinsamer Sperrbaustein vorhanden", SAVE_LOCK_PATH)

	# Vorbereitung der Zieldateien vor dem Start der Kindprozesse.
	var campaign := _base("campaign")
	var roster := _base("roster")
	var partial := _base("partial")
	var moved := _base("moved")
	var first := _base("first")
	var sweep := _base("sweep")
	var old := {"schema": "save_lock_test", "revision": 1}
	var newer := {"schema": "save_lock_test", "revision": 2}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(campaign))
	_check(bool(ACTIVE.save_checkpoint(old, _valid, campaign.path_join("active.json")).get("ok", false)), "Ausgangsstand Einsatzdatei")
	_write_plain(campaign.path_join("home.json"), "home fixture")
	var roster_path := roster.path_join("roster_v1.json")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(roster))
	_check(bool(ROSTER.reset_roster("save_lock_seed", 6, "save_lock_test", roster_path, false).get("ok", false)), "Ausgangsstand Kader")
	var roster_before := FileAccess.get_sha256(roster_path)
	_write_plain(partial.path_join("save.json"), "original-partial")
	_write_plain(moved.path_join("save.json"), "original-moved")
	_write_plain(sweep.path_join("checkpoint.json"), "original-sweep")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(first))

	# Alle Halter gleichzeitig starten.
	var pids := {}
	var bases := {"campaign": campaign, "roster": roster, "atomic_partial": partial, "atomic_moved": moved, "atomic_partial_first": first, "sweep": sweep}
	for mode: String in bases:
		pids[mode] = _spawn(mode, bases[mode])
	var all_ready := true
	for mode: String in bases:
		var ready: bool = await _wait_ready(int(pids[mode]), bases[mode], mode)
		all_ready = _check(ready, "Kindprozess haelt Sperre: " + mode) and all_ready

	# 1. Lebende fremde Instanz: nichts wird uebernommen.
	var blocked_save: Dictionary = ACTIVE.save_checkpoint(newer, _valid, campaign.path_join("active.json"))
	_check(blocked_save.get("reason") == "checkpoint_write_locked", "lebende Kampagnensperre weist Speichern ab", blocked_save)
	var blocked_lock: Dictionary = LOCK.acquire([campaign.path_join("active.json")])
	_check(not bool(blocked_lock.get("ok", true)) and blocked_lock.get("reason") == "checkpoint_write_locked", "lebende Kampagnensperre weist Sperrversuch ab", blocked_lock)
	_check(DirAccess.dir_exists_absolute(_lock_dir(campaign)), "Sperrordner der lebenden Instanz bleibt bestehen")
	var blocked_roster: Dictionary = ROSTER.reset_roster("other_seed", 6, "save_lock_test", roster_path, false)
	_check(not bool(blocked_roster.get("ok", true)) and FileAccess.get_sha256(roster_path) == roster_before, "lebende Kadersperre weist Speichern ab", blocked_roster.get("reason", ""))
	_check(ATOMIC.write_text(partial.path_join("save.json"), "parent") == ERR_BUSY and FileAccess.get_file_as_string(partial.path_join("save.json")) == "original-partial", "lebende Schreibsperre liefert ERR_BUSY und laesst Ziel unberuehrt")
	if _save_lock != null:
		_check(_save_lock.call("describe", ATOMIC.lock_path_for(partial.path_join("save.json"))) == "other_instance", "Beschreibung nennt die lebende zweite Instanz")
		_check(_save_lock.call("describe", ProjectSettings.globalize_path(partial.path_join("none.json")) + ".write-lock") == "none", "Beschreibung ohne Sperre ist none")
	else:
		_check(false, "Beschreibung nennt die lebende zweite Instanz")
		_check(false, "Beschreibung ohne Sperre ist none")

	# 1b. Startpruefung bei lebenden Fremdhaltern: nichts wird uebernommen, alle Sperren bleiben.
	if _save_lock != null:
		var live_report: Dictionary = _save_lock.call("recover_user_saves")
		_check(int(live_report.get("reclaimed", -1)) == 0 and int(live_report.get("held", 0)) >= 4, "Startpruefung laesst Sperren lebender Fremdhalter stehen", live_report)
	else:
		_check(false, "Startpruefung laesst Sperren lebender Fremdhalter stehen")
	_check(DirAccess.dir_exists_absolute(_lock_dir(campaign)) and DirAccess.dir_exists_absolute(_lock_dir(sweep)) and DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(moved.path_join("save.json"))), "nach der Startpruefung liegen die lebenden Sperren noch")

	# 2. Absturz aller Halter.
	for mode: String in bases:
		_check(await _kill(int(pids[mode])), "Kindprozess beendet: " + mode)

	# 3. Kampagne: Speichern, Sperre fuer neue Kampagne, Laden und Zusatzdatei gehen wieder.
	var retry: Dictionary = ACTIVE.save_checkpoint(newer, _valid, campaign.path_join("active.json"))
	_check(bool(retry.get("ok", false)), "nach Absturz: Einsatzstand speichert wieder", retry)
	var loaded: Dictionary = ACTIVE.load_checkpoint(_valid, campaign.path_join("active.json"))
	_check(loaded.get("payload", {}).get("revision") == 2, "nach Absturz: Einsatzstand laedt (Fortsetzen)", loaded.get("reason", ""))
	var home_hash := FileAccess.get_sha256(campaign.path_join("home.json"))
	var pending: Dictionary = HOME.save_pending_total_loss({"loss_id": "after_crash", "penalty": {}}, campaign.path_join("pending.json"), campaign.path_join("home.json"), home_hash)
	_check(bool(pending.get("ok", false)), "nach Absturz: Kampagnen-Zusatzdatei speichert", pending)
	var fresh: Dictionary = LOCK.acquire([campaign.path_join("checkpoint_v1.json")])
	_check(bool(fresh.get("ok", false)), "nach Absturz: Kampagnensperre (neue Kampagne) wird vergeben", fresh)
	if bool(fresh.get("ok", false)):
		# 4. Eigene Sperre bleibt gueltig.
		var twice: Dictionary = LOCK.acquire([campaign.path_join("checkpoint_v1.json")])
		_check(not bool(twice.get("ok", true)), "eigene gehaltene Sperre wird nicht uebernommen", twice)
		if _save_lock != null:
			_check(_save_lock.call("describe", _lock_dir(campaign)) == "own", "Beschreibung erkennt die eigene Sperre")
		else:
			_check(false, "Beschreibung erkennt die eigene Sperre")
		_check(LOCK.release(fresh), "eigene Sperre wird freigegeben")
	_check(not DirAccess.dir_exists_absolute(_lock_dir(campaign)) and _stale_dirs(campaign).is_empty(), "keine Sperr- oder Uebernahmereste im Kampagnenordner", _stale_dirs(campaign))

	# 5. Kader.
	var roster_retry: Dictionary = ROSTER.reset_roster("after_crash_seed", 6, "save_lock_test", roster_path, false)
	_check(bool(roster_retry.get("ok", false)), "nach Absturz: Kader speichert wieder", roster_retry.get("reason", ""))
	_check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(roster).path_join(".roster-write-lock")), "Kadersperre danach frei")

	# 6. Schreiber, Absturz mitten im Schreiben: Ziel bleibt, Temp-Rest wird abgeraeumt.
	var partial_path := partial.path_join("save.json")
	_check(_leftovers(partial_path).size() == 1, "Ausgangslage: eine halbe Temp-Datei liegt", _leftovers(partial_path))
	_check(ATOMIC.write_text(partial_path, "after-crash") == OK and FileAccess.get_file_as_string(partial_path) == "after-crash", "nach Absturz im Schreiben: Speichern gelingt")
	_check(_leftovers(partial_path).is_empty() and not DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(partial_path)), "Temp-Rest und Sperre abgeraeumt", _leftovers(partial_path))

	# 7. Schreiber, Absturz waehrend des Austauschs: aelterer gueltiger Stand kommt zurueck.
	var moved_path := moved.path_join("save.json")
	_check(not FileAccess.file_exists(moved_path) and _leftovers(moved_path).size() == 2, "Ausgangslage: Ziel fehlt, Temp-Datei und Sicherung liegen", _leftovers(moved_path))
	var restored := ATOMIC.write_text(moved_path, "after-restore", ATOMIC.bytes_version("original-moved".to_utf8_buffer()))
	_check(restored == OK and FileAccess.get_file_as_string(moved_path) == "after-restore", "Sicherung wurde vor dem Schreiben zurueckgelegt (Versionspruefung gegen den alten Stand)", restored)
	_check(_leftovers(moved_path).is_empty(), "Temp-Datei und Sicherung danach weg", _leftovers(moved_path))

	# 8. Schreiber, erstes Speichern abgestuerzt: ohne Sicherung bleibt die Temp-Datei erhalten.
	var first_path := first.path_join("save.json")
	_check(ATOMIC.write_text(first_path, "first-after-crash") == OK and FileAccess.get_file_as_string(first_path) == "first-after-crash", "nach Absturz beim ersten Speichern: Speichern gelingt")
	_check(_leftovers(first_path).size() == 1, "unbestaetigte Temp-Datei ohne Sicherung wird nicht vernichtet", _leftovers(first_path))

	# 9. Startpruefung: verwaiste Kampagnen- und Schreibsperre samt Sicherung, ohne einen einzigen Speicherversuch.
	var sweep_path := sweep.path_join("checkpoint.json")
	_check(DirAccess.dir_exists_absolute(_lock_dir(sweep)) and DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(sweep_path)) and not FileAccess.file_exists(sweep_path), "Ausgangslage Startpruefung: zwei verwaiste Sperren, Ziel fehlt")
	if _save_lock != null:
		var report: Dictionary = _save_lock.call("recover_user_saves")
		_check(int(report.get("reclaimed", 0)) >= 2, "Startpruefung meldet uebernommene Sperren", report)
	else:
		_check(false, "Startpruefung meldet uebernommene Sperren")
	_check(not DirAccess.dir_exists_absolute(_lock_dir(sweep)) and not DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(sweep_path)), "Startpruefung: beide Sperrordner weg (direkte dir_exists-Abfragen der Stores sind frei)")
	_check(FileAccess.get_file_as_string(sweep_path) == "original-sweep" and _leftovers(sweep_path).is_empty(), "Startpruefung: alter Stand zurueckgelegt, Reste weg", _leftovers(sweep_path))

	# 10. Altsperre ohne Besitzer: jung blockiert, alt wird uebernommen.
	var legacy := _base("legacy")
	var legacy_path := legacy.path_join("save.json")
	_write_plain(legacy_path, "legacy-original")
	DirAccess.make_dir_absolute(ATOMIC.lock_path_for(legacy_path))
	_check(ATOMIC.write_text(legacy_path, "blocked") == ERR_BUSY, "junge Altsperre ohne Besitzer blockiert")
	if _save_lock != null:
		_save_lock.set("legacy_stale_seconds", 1.0)
		await create_timer(2.5).timeout
		_check(ATOMIC.write_text(legacy_path, "legacy-after") == OK and FileAccess.get_file_as_string(legacy_path) == "legacy-after", "Altsperre ueber der Altersgrenze wird uebernommen")
		_save_lock.set("legacy_stale_seconds", float(_save_lock.get("LEGACY_STALE_SECONDS")))
	else:
		_check(false, "Altsperre ueber der Altersgrenze wird uebernommen")

	# 11. Gelungener Austausch, nur die Freigabe der Sperre scheitert: Erfolg.
	var release_path := _base("release").path_join("save.json")
	_write_plain(release_path, "before")
	# Eine fremd offen gehaltene Datei im Sperrordner (wie ein Virenscanner) laesst die Freigabe scheitern.
	var foreign_handle: Array = []
	var block_release := func(file: FileAccess, data: PackedByteArray) -> bool:
		var blocker := FileAccess.open(ATOMIC.lock_path_for(release_path).path_join("fremd.txt"), FileAccess.WRITE_READ)
		if blocker != null:
			blocker.store_string("x")
			blocker.flush()
			foreign_handle.append(blocker)
		return file.store_buffer(data)
	var release_result := ATOMIC.write_bytes(release_path, "after".to_utf8_buffer(), block_release)
	_check(foreign_handle.size() == 1 and DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(release_path)), "Freigabe der Sperre ist tatsaechlich gescheitert (Ordner liegt noch)")
	_check(release_result == OK and FileAccess.get_file_as_string(release_path) == "after", "gescheiterte Sperrfreigabe nach gelungenem Austausch meldet Erfolg", release_result)
	for handle: FileAccess in foreign_handle:
		handle.close()
	_check(ATOMIC.write_text(release_path, "again") == OK and FileAccess.get_file_as_string(release_path) == "again", "liegengebliebene Sperre ohne Halter wird beim naechsten Speichern uebernommen (auch im selben Prozess)")
	_check(not DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(release_path)) and _stale_dirs(release_path.get_base_dir()).is_empty(), "danach keine Sperr- oder Uebernahmereste", _stale_dirs(release_path.get_base_dir()))

	# 12. Wettlauf: drei Prozesse greifen gleichzeitig nach einer verwaisten Sperre.
	var race := _base("race")
	var dead := _spawn("campaign", race)
	var dead_ready: bool = await _wait_ready(dead, race, "campaign")
	var dead_killed: bool = await _kill(dead)
	_check(dead_ready and dead_killed, "verwaiste Sperre fuer den Wettlauf angelegt")
	var racers: Array[int] = []
	for i in 3:
		racers.append(_spawn("race", race))
	await create_timer(6.0).timeout
	_write_plain(race.path_join("go"), "go")
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline:
		var running := false
		for pid in racers:
			running = running or OS.is_process_running(pid)
		if not running:
			break
		await create_timer(0.1).timeout
	var winners := 0
	var results := 0
	for name in DirAccess.get_files_at(ProjectSettings.globalize_path(race)):
		if name.begins_with("result-"):
			results += 1
			if FileAccess.get_file_as_string(race.path_join(name)) == "won":
				winners += 1
	_check(results == 3, "alle drei Wettlaeufer haben ein Ergebnis", results)
	_check(winners == 1, "genau ein Wettlaeufer uebernimmt die verwaiste Sperre", winners)
	_check(not DirAccess.dir_exists_absolute(_lock_dir(race)) and _stale_dirs(race).is_empty(), "nach dem Wettlauf keine Sperr- oder Uebernahmereste", _stale_dirs(race))
	for pid in racers:
		if OS.is_process_running(pid):
			OS.kill(pid)


	# 13. Sitzung: verwaiste Schreibsperre waehrend des Laufs (M1). Einsatzstand, Heimspeichern und Einstieg gelingen.
	_session_orphan_cases()
	# 14. Gescheiterte Freigabe der Kampagnensperre nach gelungenem Speichern (M2).
	_campaign_release_failure_case()
	# 15. Reste des Schreibers: Ziel plus Sicherung, mehrere Sicherungen, alte Sicherung ohne eigenen Vorgang (N2/N3).
	await _writer_leftover_cases()
	# 16. Eigene behaltene Schreibsperre (N2).
	_own_retained_case()

	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

## Legt eine Schreibsperre an, deren Halter "gestorben" ist (Besitzerdatei liegt, kein offener Griff).
func _orphan_write_lock(path: String) -> bool:
	var lock_path := ATOMIC.lock_path_for(path)
	DirAccess.make_dir_recursive_absolute(lock_path.get_base_dir())
	if _save_lock == null:
		return DirAccess.make_dir_absolute(lock_path) == OK
	var taken: Dictionary = _save_lock.call("acquire", lock_path)
	_save_lock.call("abandon_for_test", lock_path)
	return bool(taken.get("ok", false)) and DirAccess.dir_exists_absolute(lock_path)

func _session_orphan_cases() -> void:
	var base := _base("session")
	var active_path := base.path_join("active.json")
	_check(_orphan_write_lock(active_path), "Sitzung: verwaiste Schreibsperre auf dem Einsatzstand angelegt")
	var saved: Dictionary = ACTIVE.save_checkpoint({"schema": "save_lock_test", "revision": 1}, _valid, active_path)
	_check(bool(saved.get("ok", false)), "Sitzung: Einsatzstand speichert trotz verwaister Schreibsperre", saved)
	_check(not DirAccess.dir_exists_absolute(_lock_dir(base)), "Sitzung: Kampagnensperre wurde dabei freigegeben", _lock_dir(base))
	var active_sha := FileAccess.get_sha256(active_path)
	_check(_orphan_write_lock(active_path), "Sitzung: zweite verwaiste Schreibsperre auf dem Einsatzstand angelegt")
	var archived: Dictionary = ACTIVE.archive_checkpoint(active_sha, active_path)
	_check(bool(archived.get("ok", false)) and not DirAccess.dir_exists_absolute(_lock_dir(base)), "Sitzung: Einsatzstand wird trotz verwaister Schreibsperre ausgemustert, Kampagnensperre frei", archived)
	# Einstieg (Fortsetzen/Neue Kampagne) ueber die echte Startkonfiguration auf den Standardpfaden.
	var home_path: String = HOME.DEFAULT_PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(home_path.get_base_dir()))
	_check(_orphan_write_lock(home_path), "Sitzung: verwaiste Schreibsperre auf dem Basisstand angelegt")
	var start = START.new()
	var flow := Node.new()
	var prepared: Dictionary = start.call("_prepare_checkpoint_entry_locked", flow, "new")
	_check(not bool(prepared.get("retain_lock", false)) and not String(prepared.get("message", "")).contains("Schreibfehler"), "Sitzung: Einstieg 'Neue Kampagne' wird nicht von der verwaisten Schreibsperre blockiert", prepared.get("message", ""))
	_check(not DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(home_path)), "Sitzung: verwaiste Schreibsperre am Basisstand ist abgeraeumt")
	flow.free()
	# Heimspeichern der Zusatzdatei ueber den Basisstand mit verwaister Sperre am Basisstand.
	var pending_base := _base("session_pending")
	_write_plain(pending_base.path_join("home.json"), "home fixture")
	_check(_orphan_write_lock(pending_base.path_join("home.json")), "Sitzung: verwaiste Schreibsperre auf der Heimdatei angelegt")
	var pending: Dictionary = HOME.save_pending_total_loss({"loss_id": "session", "penalty": {}}, pending_base.path_join("pending.json"), pending_base.path_join("home.json"), FileAccess.get_sha256(pending_base.path_join("home.json")))
	_check(bool(pending.get("ok", false)), "Sitzung: Zusatzdatei speichert trotz verwaister Schreibsperre", pending)

func _campaign_release_failure_case() -> void:
	var base := _base("release_campaign")
	var path := base.path_join("active.json")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
	var handles: Array = []
	var lock_dir := _lock_dir(base)
	var hold_inside := func(value: Dictionary) -> Dictionary:
		if handles.is_empty() and DirAccess.dir_exists_absolute(lock_dir):
			var blocker := FileAccess.open(lock_dir.path_join("fremd.txt"), FileAccess.WRITE_READ)
			if blocker != null:
				blocker.store_string("x")
				blocker.flush()
				handles.append(blocker)
		return _valid(value)
	var saved: Dictionary = ACTIVE.save_checkpoint({"schema": "save_lock_test", "revision": 7}, hold_inside, path)
	_check(handles.size() == 1 and DirAccess.dir_exists_absolute(lock_dir), "Kampagnensperre: Freigabe ist tatsaechlich gescheitert (Ordner liegt noch)")
	_check(bool(saved.get("ok", false)) and ACTIVE.load_checkpoint(_valid, path).get("payload", {}).get("revision") == 7, "Kampagnensperre: gescheiterte Freigabe nach gelungenem Speichern meldet Erfolg", saved)
	for handle: FileAccess in handles:
		handle.close()
	var again: Dictionary = ACTIVE.save_checkpoint({"schema": "save_lock_test", "revision": 8}, _valid, path)
	_check(bool(again.get("ok", false)) and not DirAccess.dir_exists_absolute(lock_dir), "Kampagnensperre: liegengebliebener Ordner wird beim naechsten Speichern uebernommen", again)
	# Ein echter Fehler bleibt sichtbar, auch wenn die Freigabe scheitert.
	handles.clear()
	# Veraltete erwartete Version: der Schreiber lehnt unter der Sperre ab (echter Fehler active_checkpoint_changed).
	var invalid: Dictionary = ACTIVE.save_checkpoint({"schema": "save_lock_test", "revision": 9}, hold_inside, path, Callable(), "sha256:" + "0".repeat(64))
	_check(handles.size() == 1 and invalid.get("reason", "") == "active_checkpoint_changed" and ACTIVE.load_checkpoint(_valid, path).get("payload", {}).get("revision") == 8, "Kampagnensperre: echter Fehler wird trotz gescheiterter Freigabe gemeldet", [handles.size(), invalid])
	for handle: FileAccess in handles:
		handle.close()

func _plant(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _writer_leftover_cases() -> void:
	var base := ProjectSettings.globalize_path(_base("leftovers"))
	DirAccess.make_dir_recursive_absolute(base)
	# a) Absturz nach ReplaceFileW, vor DeleteFileW: Ziel ist neu, Sicherung (ohne eigene Temp-Datei) ist alt.
	var a := base.path_join("a.json")
	_plant(a, "neu")
	_plant(a + ".tmp-1-1-1.backup", "alt")
	_check(_orphan_write_lock(a), "Reste a: verwaiste Sperre angelegt")
	_check(ATOMIC.recover_stale_lock(a) == "reclaimed" and FileAccess.get_file_as_string(a) == "neu" and _leftovers(a).is_empty(), "Reste a: Ziel bleibt, Sicherung wird geloescht statt zurueckgelegt", _leftovers(a))
	# b) Zwei abgebrochene Vorgaenge (je Temp-Datei und Sicherung): die juengste Sicherung gewinnt.
	var b := base.path_join("b.json")
	_plant(b + ".tmp-1-1-1", "temp-aelter")
	_plant(b + ".tmp-1-1-1.backup", "stand-aelter")
	await create_timer(1.2).timeout
	_plant(b + ".tmp-2-2-2", "temp-juenger")
	_plant(b + ".tmp-2-2-2.backup", "stand-juenger")
	_check(_orphan_write_lock(b), "Reste b: verwaiste Sperre angelegt")
	_check(ATOMIC.recover_stale_lock(b) == "reclaimed" and FileAccess.get_file_as_string(b) == "stand-juenger" and _leftovers(b).is_empty(), "Reste b: juengste Sicherung wird zurueckgelegt, Reste weg", [FileAccess.get_file_as_string(b), _leftovers(b)])
	# c) N3: alte Sicherung eines frueher gelungenen Speicherns (ohne eigene Temp-Datei), Ziel absichtlich entfernt,
	#    danach stuerzt ein erstes Schreiben ab: der veraltete Inhalt darf nicht zurueckkommen.
	var c := base.path_join("c.json")
	_plant(c + ".tmp-1-1-1.backup", "veraltet")
	_plant(c + ".tmp-3-3-3", "halb")
	_check(_orphan_write_lock(c), "Reste c: verwaiste Sperre angelegt")
	ATOMIC.recover_stale_lock(c)
	_check(not FileAccess.file_exists(c), "Reste c: veraltete Sicherung ohne eigenen Vorgang wird nicht zurueckgelegt", FileAccess.get_file_as_string(c))
	# d) Die native Wiederherstellung ueberschreibt nie ein vorhandenes Ziel.
	var d := base.path_join("d.json")
	_plant(d, "fremder-schreiber")
	_plant(d + ".backup", "alt")
	if ClassDB.class_exists("NativeFileExchange"):
		var native = ClassDB.instantiate("NativeFileExchange")
		_check(not bool(native.call("restore_backup_if_missing", d, d + ".backup")) and FileAccess.get_file_as_string(d) == "fremder-schreiber" and FileAccess.file_exists(d + ".backup"), "restore_backup_if_missing ueberschreibt kein vorhandenes Ziel")
	else:
		_check(false, "restore_backup_if_missing ueberschreibt kein vorhandenes Ziel (Erweiterung fehlt)")

func _fail_exchange_keep_backup(_temporary: String, target: String, backup: String) -> Dictionary:
	DirAccess.rename_absolute(target, backup)
	return {"ok": false, "backup_retained": true, "target_present": false, "win32_error": 1177}

func _own_retained_case() -> void:
	var path := _base("own").path_join("roster_v1.json")
	_write_plain(path, "alt")
	var busy := ATOMIC.write_bytes(path, "neu".to_utf8_buffer(), Callable(), _fail_exchange_keep_backup)
	var lock_path := ATOMIC.lock_path_for(path)
	_check(busy == ERR_BUSY and DirAccess.dir_exists_absolute(lock_path), "eigene Sperre nach unsicherem Austausch bleibt gehalten", busy)
	_check(ATOMIC.recover_stale_lock(path) == "held" and ATOMIC.is_write_locked(path), "is_write_locked meldet die eigene behaltene Sperre als gehalten")
	if _save_lock != null:
		_check(_save_lock.call("describe", lock_path) == "own", "Beschreibung der eigenen behaltenen Sperre ist own")
	else:
		_check(false, "Beschreibung der eigenen behaltenen Sperre ist own")
	var menu = MENU.instantiate()
	var text: String = menu.call("_roster_save_failure_text", {"lock_path": lock_path}, "fallback")
	_check(text.contains("neu starten"), "Kadertext bei eigener Sperre: Spiel neu starten", text)
	menu.free()

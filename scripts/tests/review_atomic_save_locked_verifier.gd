extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SCENARIO = preload("res://scripts/mission/mission_scenario_data.gd")
const ROSTER = preload("res://scripts/meta/player_roster_store.gd")
const GENERATOR = preload("res://scripts/meta/start_roster_generator.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const SAVE_LOCK = preload("res://scripts/core/save_lock.gd")
const EDITOR: PackedScene = preload("res://scenes/editor/map_editor.tscn")
const MENU: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const MAP_PATH = "user://review_atomic_map.json"
const SCENARIO_PATH = "user://review_atomic_scenario.json"
const ROSTER_PATH = "user://review_atomic_profile/roster_v1.json"
const PROFILE = "review_atomic"
var checks := 0
var failures := 0
var injected_backup := ""

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func fail_after_open(_file: FileAccess, _data: PackedByteArray) -> bool:
	return false

func fail_after_partial(file: FileAccess, data: PackedByteArray) -> bool:
	file.store_buffer(data.slice(0, maxi(1, int(data.size() / 2))))
	return false

func concurrent_write(path: String, data: PackedByteArray) -> int:
	return ATOMIC.write_bytes(path, data)

func fail_after_old_name_moved(_temporary: String, target: String, backup: String) -> Dictionary:
	injected_backup = backup
	var moved := DirAccess.rename_absolute(target, backup)
	return {"ok": false, "backup_retained": moved == OK, "target_present": false, "win32_error": 1177}

## Erstes Speichern: MoveFileExW scheitert (z. B. Virenscanner haelt die Temp-Datei), kein Ziel entsteht.
func fail_first_move(_temporary: String, _target: String, _backup: String) -> Dictionary:
	return {"ok": false, "restored": false, "backup_retained": false, "target_present": false, "win32_error": 32}

## Erstes Speichern scheitert, weil ein fremder Schreiber das Ziel inzwischen angelegt hat.
func fail_first_move_foreign_target(_temporary: String, target: String, _backup: String) -> Dictionary:
	var foreign := FileAccess.open(target, FileAccess.WRITE)
	foreign.store_string("foreign-writer")
	foreign.close()
	return {"ok": false, "restored": false, "backup_retained": false, "target_present": true, "win32_error": 183}

## Vorhandenes Ziel geht beim Austausch verloren, ohne dass eine Sicherung entsteht.
func fail_target_lost_without_backup(_temporary: String, target: String, _backup: String) -> Dictionary:
	DirAccess.rename_absolute(target, target + ".gone")
	return {"ok": false, "restored": false, "backup_retained": false, "target_present": false, "win32_error": 1176}

## Ziel fehlte, ein fremder Schreiber legt es an, der native Teil meldet es aber nicht.
func fail_first_move_unreported_target(_temporary: String, target: String, _backup: String) -> Dictionary:
	var foreign := FileAccess.open(target, FileAccess.WRITE)
	foreign.store_string("unreported-writer")
	foreign.close()
	return {"ok": false, "restored": false, "backup_retained": false, "target_present": false, "win32_error": 32}

func remove_temporaries(path: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	for name in DirAccess.get_files_at(absolute.get_base_dir()):
		if name.begins_with(absolute.get_file() + ".tmp-"):
			DirAccess.remove_absolute(absolute.get_base_dir().path_join(name))

func leftover_temporaries(path: String) -> int:
	var absolute := ProjectSettings.globalize_path(path)
	var count := 0
	for name in DirAccess.get_files_at(absolute.get_base_dir()):
		if name.begins_with(absolute.get_file() + ".tmp-"):
			count += 1
	return count

func remove_if_present(path: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(absolute):
		DirAccess.remove_absolute(absolute)
	if DirAccess.dir_exists_absolute(absolute + ".write-lock"):
		DirAccess.remove_absolute(absolute + ".write-lock")

func _run() -> void:
	var isolated: Dictionary = GUARD.verdict_from_environment()
	if not isolated.ok:
		print("ISOLATION REFUSED: ", isolated.reason)
		quit(2)
		return
	if OS.get_name() != "Windows":
		print("Windows required for locked destination test")
		quit(2)
		return
	var map = MAP.load_from_file("res://maps/test_mission.json")
	check(map.save_to_file(MAP_PATH) == OK, "map fixture")
	var digest := FileAccess.get_sha256(MAP_PATH)
	var replacement := "incomplete replacement".to_utf8_buffer()
	check(ATOMIC.write_bytes(MAP_PATH, replacement, fail_after_open) != OK and FileAccess.get_sha256(MAP_PATH) == digest, "failure after opening temporary preserves map")
	check(ATOMIC.write_bytes(MAP_PATH, replacement, fail_after_partial) != OK and FileAccess.get_sha256(MAP_PATH) == digest, "partial temporary write preserves map")
	var failure_path := "user://review_atomic_interrupted_exchange.json"
	var failure_file := FileAccess.open(failure_path, FileAccess.WRITE)
	failure_file.store_string("old-content")
	failure_file.close()
	var original_hash := FileAccess.get_sha256(failure_path)
	check(ATOMIC.write_bytes(failure_path, replacement, Callable(), fail_after_old_name_moved) == ERR_BUSY, "exchange failure retains lock")
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(failure_path) + ".write-lock") and FileAccess.get_sha256(injected_backup) == original_hash, "exchange failure preserves old bytes and blocks retries")
	check(ATOMIC.write_text(failure_path, "must-not-replace") == ERR_BUSY, "uncertain exchange rejects retry")
	# SP2/KE2: keine Handrettung mehr. Nach dem Ende des haltenden Prozesses (hier nachgestellt) uebernimmt der
	# naechste Zugriff die Sperre und legt die Sicherung ueber restore_backup_if_missing zurueck.
	SAVE_LOCK.abandon_for_test(ATOMIC.lock_path_for(failure_path))
	check(ATOMIC.recover_stale_lock(failure_path) == "reclaimed" and FileAccess.get_sha256(failure_path) == original_hash, "takeover after owner exit restores saved original")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(failure_path) + ".write-lock") and not FileAccess.file_exists(injected_backup) and leftover_temporaries(failure_path) == 0, "takeover clears lock, backup and temporary")
	var first_path := "user://review_atomic_first_save/first.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(first_path).get_base_dir())
	remove_if_present(first_path)
	var first_result := ATOMIC.write_bytes(first_path, replacement, Callable(), fail_first_move)
	check(first_result != OK and first_result != ERR_BUSY, "failed first save reports ordinary write error (got %d)" % first_result)
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(first_path) + ".write-lock"), "failed first save releases lock")
	check(leftover_temporaries(first_path) == 0 and not FileAccess.file_exists(first_path), "failed first save leaves no temporary and no target")
	check(ATOMIC.write_bytes(first_path, replacement) == OK and FileAccess.get_file_as_bytes(first_path) == replacement, "second first-save attempt succeeds")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(first_path) + ".write-lock") and leftover_temporaries(first_path) == 0, "successful retry leaves no lock and no temporary")
	var foreign_path := "user://review_atomic_first_save/foreign.json"
	remove_if_present(foreign_path)
	var foreign_result := ATOMIC.write_bytes(foreign_path, replacement, Callable(), fail_first_move_foreign_target)
	check(foreign_result != OK and foreign_result != ERR_BUSY and FileAccess.get_file_as_string(foreign_path) == "foreign-writer", "first save racing a foreign creator keeps foreign target")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(foreign_path) + ".write-lock") and leftover_temporaries(foreign_path) == 0, "first save racing a foreign creator releases lock and temporary")
	var lost_path := "user://review_atomic_first_save/lost.json"
	var lost_lock := ProjectSettings.globalize_path(lost_path) + ".write-lock"
	remove_if_present(lost_path)
	remove_temporaries(lost_path)
	var lost_file := FileAccess.open(lost_path, FileAccess.WRITE)
	lost_file.store_string("only-copy")
	lost_file.close()
	check(ATOMIC.write_bytes(lost_path, replacement, Callable(), fail_target_lost_without_backup) == ERR_BUSY, "existing target lost without backup keeps busy result")
	check(DirAccess.dir_exists_absolute(lost_lock) and leftover_temporaries(lost_path) == 1, "existing target lost without backup keeps lock and one temporary")
	check(ATOMIC.write_text(lost_path, "must-not-replace") == ERR_BUSY and leftover_temporaries(lost_path) == 1, "existing target lost without backup rejects retry")
	remove_temporaries(lost_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(lost_path) + ".gone")
	DirAccess.remove_absolute(lost_lock)
	var unreported_path := "user://review_atomic_first_save/unreported.json"
	var unreported_lock := ProjectSettings.globalize_path(unreported_path) + ".write-lock"
	remove_if_present(unreported_path)
	remove_temporaries(unreported_path)
	check(ATOMIC.write_bytes(unreported_path, replacement, Callable(), fail_first_move_unreported_target) == ERR_BUSY, "first save with unreported foreign target keeps busy result")
	check(DirAccess.dir_exists_absolute(unreported_lock) and leftover_temporaries(unreported_path) == 1 and FileAccess.get_file_as_string(unreported_path) == "unreported-writer", "first save with unreported foreign target keeps lock, temporary and foreign target")
	remove_temporaries(unreported_path)
	remove_if_present(unreported_path)
	var held := FileAccess.open(MAP_PATH, FileAccess.READ)
	map.set_map_name("changed map")
	check(map.save_to_file(MAP_PATH) != OK, "locked map replacement fails")
	check(FileAccess.get_sha256(MAP_PATH) == digest, "failed map replacement preserves original hash")
	var editor = EDITOR.instantiate()
	editor.set("map_file_path", MAP_PATH)
	editor.set("_palette_authoring_preferences_path", "user://review_atomic_prefs.json")
	root.add_child(editor)
	for i in 5: await process_frame
	editor.get("_terrain_map_data").call("set_map_name", "edited map")
	editor.call("_mark_dirty", true)
	check(int(editor.call("_save_current_map")) != OK and bool(editor.get("_dirty")), "failed editor save retains dirty state")
	check(String(editor.get("_status_note")).contains("konnte nicht gespeichert") and FileAccess.get_sha256(MAP_PATH) == digest, "failed editor save is visible and preserves original")
	# SP2/KE2: Ein echt gesperrter Pfad (hier eine junge fremde Sperre) nennt die zweite Instanz, keine Handrettung.
	var editor_lock := ATOMIC.lock_path_for(MAP_PATH)
	check(DirAccess.make_dir_absolute(editor_lock) == OK, "simulated foreign map lock")
	check(int(editor.call("_save_current_map")) == ERR_BUSY, "locked editor save reports busy")
	var busy_note := String(editor.get("_status_note"))
	check(busy_note.contains("zweite laufende") and not busy_note.contains("leeren Ordner"), "locked editor save names the second instance instead of a manual recovery")
	DirAccess.remove_absolute(editor_lock)
	editor.set("_current_map_path", "user://previous_editor_path.json")
	editor.call("_on_save_as_file_selected", MAP_PATH)
	check(editor.get("_current_map_path") == "user://previous_editor_path.json" and bool(editor.get("_dirty")), "failed Save As keeps previous path and dirty draft")
	editor.queue_free()
	for i in 3: await process_frame
	held.close()
	check(map.save_to_file(MAP_PATH) == OK and MAP.load_from_file(MAP_PATH).get_map_name() == "changed map", "map retry loads new contents")
	var scenario = SCENARIO.new({"scenario_id":"before", "display_name":"Before", "map_file_path":MAP_PATH})
	check(scenario.save_to_file(SCENARIO_PATH) == OK, "scenario fixture")
	digest = FileAccess.get_sha256(SCENARIO_PATH)
	held = FileAccess.open(SCENARIO_PATH, FileAccess.READ)
	scenario.scenario_id = "after"
	check(scenario.save_to_file(SCENARIO_PATH) != OK, "locked scenario replacement fails")
	check(FileAccess.get_sha256(SCENARIO_PATH) == digest, "failed scenario replacement preserves original hash")
	held.close()
	check(scenario.save_to_file(SCENARIO_PATH) == OK and SCENARIO.load_from_file(SCENARIO_PATH).scenario_id == "after", "scenario retry loads new contents")
	var roster: Dictionary = GENERATOR.generate_start_roster("review_atomic_before", 6, PROFILE)
	check(ROSTER.save_roster(roster, PROFILE, ROSTER_PATH).ok, "profile fixture")
	digest = FileAccess.get_sha256(ROSTER_PATH)
	check(not ROSTER.save_roster({}, PROFILE, ROSTER_PATH).ok and FileAccess.get_sha256(ROSTER_PATH) == digest, "invalid roster validation preserves active hash")
	var menu = MENU.instantiate()
	menu.set("_start_roster_profile_id", PROFILE)
	menu.set("_start_roster_save_path", ROSTER_PATH)
	root.add_child(menu)
	for i in 4: await process_frame
	menu.call("open_team_editor")
	for i in 2: await process_frame
	digest = FileAccess.get_sha256(ROSTER_PATH)
	held = FileAccess.open(ROSTER_PATH, FileAccess.READ)
	var next_roster: Dictionary = GENERATOR.generate_start_roster("review_atomic_after", 6, PROFILE)
	check(not ROSTER.save_roster(next_roster, PROFILE, ROSTER_PATH).ok, "locked profile replacement fails")
	check(FileAccess.get_sha256(ROSTER_PATH) == digest, "failed profile replacement preserves original hash")
	menu.set("_start_roster", next_roster)
	var menu_save: Dictionary = menu.call("_save_start_roster_state", "atomic_test")
	var summary: Label = menu.get("_team_editor_summary_label")
	check(not menu_save.ok and summary != null and summary.is_visible_in_tree() and summary.text.contains("konnte nicht gespeichert"), "failed team save is visible within team editor")
	menu.queue_free()
	for i in 2: await process_frame
	held.close()
	check(ROSTER.save_roster(next_roster, PROFILE, ROSTER_PATH).ok and ROSTER.load_roster(PROFILE, ROSTER_PATH).roster.seed == "review_atomic_after", "profile retry loads new contents")
	var archived: Dictionary = ROSTER.archive_existing_roster(PROFILE, ROSTER_PATH)
	check(archived.ok, "archive fixture")
	var archive_path: String = archived.archive_path
	check(ROSTER.save_roster(roster, PROFILE, ROSTER_PATH).ok, "distinct active profile fixture")
	var archive_digest := FileAccess.get_sha256(archive_path)
	digest = FileAccess.get_sha256(ROSTER_PATH)
	var lock_path: String = ProjectSettings.globalize_path(ROSTER_PATH.get_base_dir().path_join(".roster-write-lock"))
	check(DirAccess.make_dir_absolute(lock_path) == OK, "simulated concurrent transaction owns lock")
	var blocked: Dictionary = ROSTER.save_roster(next_roster, PROFILE, ROSTER_PATH)
	check(not blocked.ok and FileAccess.get_sha256(ROSTER_PATH) == digest, "concurrent profile writer is rejected without changing active")
	var message_menu = MENU.instantiate()
	var recovery: String = message_menu.call("_roster_save_failure_text", blocked, "fallback")
	# SP2/KE2: keine Handrettung mehr; eine echte Sperre nennt die zweite laufende Instanz.
	check(recovery.contains("zweite laufende Spielinstanz") and not recovery.contains(lock_path), "blocked writer names the second running instance instead of a manual recovery")
	var nested_missing: String = message_menu.call("_roster_save_failure_text", {"save": {"error": ERR_UNAVAILABLE}}, "fallback")
	check(nested_missing.contains("Speicherkomponente fehlt"), "nested activation error reports missing component")
	var startup_lock: String = message_menu.call("_roster_save_failure_text", {"save_error": ERR_BUSY, "lock_path": lock_path}, "fallback")
	check(startup_lock.contains("zweite laufende Spielinstanz"), "startup lock error names the second running instance")
	message_menu.free()
	check(not ROSTER.save_roster(roster, PROFILE, archive_path).ok and FileAccess.get_sha256(archive_path) == archive_digest, "concurrent archive editor is rejected")
	check(not ROSTER.activate_roster_entry(archive_path, PROFILE, ROSTER_PATH).ok and FileAccess.get_sha256(ROSTER_PATH) == digest and FileAccess.get_sha256(archive_path) == archive_digest, "concurrent activation is rejected preserving active and source")
	check(not ROSTER.delete_roster_entry(archive_path, PROFILE, ROSTER_PATH).ok and FileAccess.get_sha256(archive_path) == archive_digest, "concurrent archive deletion is rejected")
	check(DirAccess.remove_absolute(lock_path) == OK, "simulated owner releases lock")
	var invalid_archive_path := ROSTER_PATH.get_base_dir().path_join("archive/invalid.json")
	var invalid_archive := FileAccess.open(invalid_archive_path, FileAccess.WRITE)
	invalid_archive.store_string("[]")
	invalid_archive.close()
	var invalid_hash := FileAccess.get_sha256(invalid_archive_path)
	check(not ROSTER.activate_roster_entry(invalid_archive_path, PROFILE, ROSTER_PATH).ok and FileAccess.get_sha256(ROSTER_PATH) == digest and FileAccess.get_sha256(invalid_archive_path) == invalid_hash, "invalid archive leaves active and archive intact")
	held = FileAccess.open(ROSTER_PATH, FileAccess.READ)
	var activation: Dictionary = ROSTER.activate_roster_entry(archive_path, PROFILE, ROSTER_PATH)
	check(not activation.ok, "locked archive activation fails")
	check(FileAccess.get_sha256(ROSTER_PATH) == digest, "failed activation preserves active hash")
	check(FileAccess.file_exists(archive_path) and FileAccess.get_sha256(archive_path) == archive_digest, "failed activation preserves source archive")
	held.close()
	activation = ROSTER.activate_roster_entry(archive_path, PROFILE, ROSTER_PATH)
	check(activation.ok and ROSTER.load_roster(PROFILE, ROSTER_PATH).roster.seed == "review_atomic_after", "activation retry restores archived roster")
	check(not FileAccess.file_exists(archive_path) and activation.removed_activated_archive, "validated activation releases archived source")
	var shared_path := "user://review_atomic_concurrent.bin"
	var data_a := ("A".repeat(200000)).to_utf8_buffer()
	var data_b := ("B".repeat(200000)).to_utf8_buffer()
	var thread_a := Thread.new()
	var thread_b := Thread.new()
	thread_a.start(concurrent_write.bind(shared_path, data_a))
	thread_b.start(concurrent_write.bind(shared_path, data_b))
	var result_a: int = thread_a.wait_to_finish()
	var result_b: int = thread_b.wait_to_finish()
	var result_data := FileAccess.get_file_as_bytes(shared_path)
	check(result_a == OK or result_b == OK, "at least one concurrent writer completes")
	check(result_data == data_a or result_data == data_b, "concurrent writers publish one complete version")
	print("REVIEW_ATOMIC_LOCKED checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

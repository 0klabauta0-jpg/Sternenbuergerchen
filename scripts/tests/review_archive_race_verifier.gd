extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/player_roster_store.gd")
const GENERATOR = preload("res://scripts/meta/start_roster_generator.gd")
var checks := 0
var failures := 0
func _init() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)
func _run() -> void:
	if not GUARD.verdict_from_environment().ok:
		quit(2)
		return
	for operation in ["activate", "delete"]:
		await _case(operation)
	print("REVIEW_ARCHIVE_RACE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
func _case(operation: String) -> void:
	var case_name := "review_archive_race_%s_%d_%d" % [operation, OS.get_process_id(), Time.get_ticks_usec()]
	var base := "user://" + case_name
	var active := base.path_join("roster_v1.json")
	var archive := base.path_join("archive/source.json")
	var roster: Dictionary = GENERATOR.generate_start_roster("old", 6, "race")
	check(STORE.save_roster(roster, "race", active).ok, operation + " active fixture")
	check(STORE.save_roster(roster, "race", archive).ok, operation + " archive fixture")
	var before := FileAccess.get_sha256(archive)
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://scripts/tests/review_archive_race_child.gd", "--", case_name]))
	check(pid > 0, operation + " child started")
	if pid <= 0: return
	var deadline := Time.get_ticks_msec() + 18000
	while not FileAccess.file_exists(base.path_join("ready")) and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	var ready := FileAccess.file_exists(base.path_join("ready"))
	check(ready, operation + " child holds archive lock")
	if ready:
		var rejected: Dictionary = STORE.activate_roster_entry(archive, "race", active) if operation == "activate" else STORE.delete_roster_entry(archive, "race", active)
		check(not rejected.get("ok", false) and rejected.get("reason", "") == "roster_write_locked" and FileAccess.get_sha256(archive) == before, operation + " blocked without losing source")
		var release := FileAccess.open(base.path_join("release"), FileAccess.WRITE)
		release.store_string("release")
		release.close()
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	if OS.is_process_running(pid): OS.kill(pid)
	check(FileAccess.get_file_as_string(base.path_join("done")) == "ok", operation + " child saved archive")
	var saved: Dictionary = STORE.load_roster("race", archive)
	check(saved.get("ok", false) and saved.roster.seed == "child_saved", operation + " newer source exists")
	if operation == "activate":
		var retry: Dictionary = STORE.activate_roster_entry(archive, "race", active)
		var result: Dictionary = STORE.load_roster("race", active)
		check(retry.get("ok", false) and result.get("ok", false) and result.roster.seed == "child_saved", "activation adopts successful child save")
	else:
		var retry: Dictionary = STORE.delete_roster_entry(archive, "race", active)
		check(retry.get("ok", false) and not FileAccess.file_exists(archive), "deletion works on deliberate retry")

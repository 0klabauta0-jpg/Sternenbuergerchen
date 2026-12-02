extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/player_roster_store.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if not GUARD.verdict_from_environment().ok:
		print("ISOLATION REFUSED")
		quit(2)
		return
	var case_name := "review_ensure_pair_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var base := "user://" + case_name
	var path := base.path_join("roster_v1.json")
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://scripts/tests/review_ensure_lock_child.gd", "--", case_name]))
	if pid <= 0:
		print("FAIL: cannot start isolated child")
		quit(1)
		return
	var deadline := Time.get_ticks_msec() + 12000
	while not FileAccess.file_exists(base.path_join("ready")) and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	var ok := FileAccess.file_exists(base.path_join("ready"))
	if ok:
		var concurrent: Dictionary = STORE.ensure_roster("second_process", 6, "review_pair", path)
		ok = not concurrent.get("ok", false) and not FileAccess.file_exists(path)
		var release := FileAccess.open(base.path_join("release"), FileAccess.WRITE)
		release.store_string("release")
		release.close()
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	if OS.is_process_running(pid):
		OS.kill(pid)
		ok = false
	if ok:
		ok = FileAccess.get_file_as_string(base.path_join("done")) == "ok"
	if ok:
		var before := FileAccess.get_sha256(path)
		var retry: Dictionary = STORE.ensure_roster("second_process", 6, "review_pair", path)
		ok = retry.get("ok", false) and retry.roster.seed == "first_process" and FileAccess.get_sha256(path) == before
	print("REVIEW_ENSURE_TWO_PROCESS %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

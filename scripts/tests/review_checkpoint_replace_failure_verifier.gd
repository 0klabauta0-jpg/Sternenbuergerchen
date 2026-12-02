extends SceneTree
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _init() -> void: call_deferred("_run")
func _valid(value: Dictionary) -> Dictionary: return {"ok":value.get("schema") == "checkpoint_lock_test"}
func _old_home(_value: Dictionary) -> Dictionary: return {"ok":false,"reason":"active_home_mismatch"}

func _run() -> void:
	if OS.get_name() != "Windows" or not GUARD.verdict_from_environment().ok: quit(2); return
	var base := "user://campaigns/review_replace_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var target := base.path_join("active.json")
	var old := {"schema":"checkpoint_lock_test", "revision":1}
	var newer := {"schema":"checkpoint_lock_test", "revision":2}
	var ok: bool = ACTIVE.save_checkpoint(old, _valid, target).get("ok",false)
	var before := FileAccess.get_sha256(target)
	var ready := ProjectSettings.globalize_path(base.path_join("ready"))
	var release := ProjectSettings.globalize_path(base.path_join("release"))
	var pid := OS.create_process("powershell.exe", PackedStringArray(["-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", ProjectSettings.globalize_path("res://scripts/tests/review_checkpoint_exclusive_file.ps1"), "-Target", ProjectSettings.globalize_path(target), "-Ready", ready, "-Release", release]))
	var deadline := Time.get_ticks_msec() + 25000
	while pid > 0 and OS.is_process_running(pid) and not FileAccess.file_exists(ready) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	var acquired := FileAccess.file_exists(ready)
	ok = ok and acquired
	if acquired:
		var result: Dictionary = ACTIVE.save_checkpoint(newer, _valid, target, _old_home)
		ok = ok and result.get("reason", "") == "checkpoint_replace_failed"
		var signal_file := FileAccess.open(release, FileAccess.WRITE)
		signal_file.store_string("release")
		signal_file.close()
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid); ok = false
	var archive := target.trim_suffix(".json") + ".retired-" + before + ".json"
	ok = ok and FileAccess.get_sha256(target) == before and FileAccess.get_sha256(archive) == before
	var retry: Dictionary = ACTIVE.save_checkpoint(newer, _valid, target, _old_home)
	ok = ok and retry.get("ok",false) and ACTIVE.load_checkpoint(_valid,target).get("payload",{}).get("revision") == 2
	print("REVIEW_CHECKPOINT_REPLACE_FAILURE ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

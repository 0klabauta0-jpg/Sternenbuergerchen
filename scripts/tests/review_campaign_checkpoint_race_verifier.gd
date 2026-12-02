extends SceneTree
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _init() -> void: call_deferred("_run")
func _valid(value: Dictionary) -> Dictionary: return {"ok":value.get("schema") == "checkpoint_lock_test"}

func _run() -> void:
	if not GUARD.verdict_from_environment().ok: quit(2); return
	var name := "review_campaign_lock_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var base := "user://campaigns/" + name
	var active := base.path_join("active.json")
	var home := base.path_join("home.json")
	var pending := base.path_join("pending.json")
	var old := {"schema":"checkpoint_lock_test", "revision":1}
	var newer := {"schema":"checkpoint_lock_test", "revision":2}
	var ok: bool = ACTIVE.save_checkpoint(old, _valid, active).get("ok",false)
	var before := FileAccess.get_sha256(active)
	var file := FileAccess.open(home, FileAccess.WRITE)
	file.store_string("home fixture")
	file.close()
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://scripts/tests/review_campaign_checkpoint_lock_child.gd", "--", name]))
	var deadline := Time.get_ticks_msec() + 25000
	while pid > 0 and OS.is_process_running(pid) and not FileAccess.file_exists(base.path_join("ready")) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	var ready := FileAccess.file_exists(base.path_join("ready"))
	ok = ok and ready
	if ready:
		var save: Dictionary = ACTIVE.save_checkpoint(newer, _valid, active)
		var archive: Dictionary = ACTIVE.archive_checkpoint(before, active)
		var loss: Dictionary = HOME.save_pending_total_loss({"loss_id":"loss", "penalty":{}}, pending, home)
		ok = ok and save.get("reason") == "checkpoint_write_locked" and archive.get("reason") == "checkpoint_write_locked" and loss.get("reason") == "checkpoint_write_locked"
		ok = ok and FileAccess.get_sha256(active) == before and not FileAccess.file_exists(pending)
		var release := FileAccess.open(base.path_join("release"), FileAccess.WRITE)
		release.store_string("release")
		release.close()
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid); ok = false
	var retry: Dictionary = ACTIVE.save_checkpoint(newer, _valid, active)
	ok = ok and retry.get("ok",false) and ACTIVE.load_checkpoint(_valid,active).get("payload",{}).get("revision") == 2
	print("REVIEW_CAMPAIGN_CHECKPOINT_RACE ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

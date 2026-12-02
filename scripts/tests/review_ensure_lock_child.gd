extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/player_roster_store.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not GUARD.verdict_from_environment().ok or args.size() != 1 or not args[0].begins_with("review_ensure_pair_"):
		quit(2)
		return
	var base := "user://" + args[0]
	var path := base.path_join("roster_v1.json")
	var lock: Dictionary = STORE._acquire_roster_lock(path)
	if not lock.ok:
		quit(3)
		return
	var ready := FileAccess.open(base.path_join("ready"), FileAccess.WRITE)
	ready.store_string("locked")
	ready.close()
	var deadline := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(base.path_join("release")) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	if not FileAccess.file_exists(base.path_join("release")):
		STORE._release_roster_lock(lock, {"ok": false})
		quit(4)
		return
	var result: Dictionary = STORE._ensure_roster_unlocked("first_process", 6, "review_pair", path)
	result = STORE._release_roster_lock(lock, result)
	var done := FileAccess.open(base.path_join("done"), FileAccess.WRITE)
	done.store_string("ok" if result.get("ok", false) else "failed")
	done.close()
	quit(0 if result.get("ok", false) else 5)

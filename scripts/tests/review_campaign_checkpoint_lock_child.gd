extends SceneTree
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _init() -> void: call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not GUARD.verdict_from_environment().ok or args.size() != 1 or not args[0].begins_with("review_campaign_lock_"):
		quit(2)
		return
	var base := "user://campaigns/" + args[0]
	var lease: Dictionary = LOCK.acquire([base.path_join("active.json")])
	if not lease.ok: quit(3); return
	var ready := FileAccess.open(base.path_join("ready"), FileAccess.WRITE)
	ready.store_string("ready")
	ready.close()
	var deadline := Time.get_ticks_msec() + 30000
	while not FileAccess.file_exists(base.path_join("release")) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	var released := FileAccess.file_exists(base.path_join("release")) and LOCK.release(lease)
	quit(0 if released else 4)

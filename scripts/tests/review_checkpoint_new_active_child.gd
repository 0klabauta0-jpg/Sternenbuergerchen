extends SceneTree
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _init() -> void: call_deferred("_run")
func _valid(value: Dictionary) -> Dictionary: return {"ok":value.get("schema") == "checkpoint_lock_test"}
func _run() -> void:
	if not GUARD.verdict_from_environment().ok: quit(2); return
	var result: Dictionary = ACTIVE.save_checkpoint({"schema":"checkpoint_lock_test", "revision":1}, _valid)
	if not result.get("ok",false): quit(1); return
	var file := FileAccess.open("user://campaigns/introduction/review_new_active_done", FileAccess.WRITE)
	file.store_string("done")
	file.close()
	quit(0)

extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
func _initialize()->void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	var result:Dictionary=HOME.save_checkpoint({},HOME.DEFAULT_PATH)
	print("V1_CAPTURE_CHILD reason=",result.get("reason",""))
	quit(0 if result.get("reason","")=="checkpoint_write_locked" else 1)

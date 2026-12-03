extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _init() -> void: call_deferred("finish")
func finish() -> void:
 if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
 await process_frame
 print("P8_EMPTY_EXIT")
 quit()

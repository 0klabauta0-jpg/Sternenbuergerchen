extends "res://scripts/tests/campaign_intro_loop_smoke.gd"
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _run() -> void:
 if not ISOLATION.require_isolated_user_data(): return
 if not _check(STORE.load_checkpoint().get("ok",false),"new home file exists from prior process"):
  await _finish(); return
 START.request_start(self,"campaign","continue")
 _flow=FLOW.instantiate(); root.add_child(_flow)
 await process_frame
 _runtime=_flow.get("_singleplayer_runtime")
 _check(is_instance_valid(_runtime),"real home checkpoint continues in new process")
 print("P6_NEW_HOME_CONTINUE start_error=",root.get_meta("campaign_start_error","")," failures=",_failed)
 await _finish()
func _finish() -> void:
 if is_instance_valid(_flow): _flow.queue_free()
 await process_frame
 quit(1 if _failed else 0)

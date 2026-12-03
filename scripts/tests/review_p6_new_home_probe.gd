extends "res://scripts/tests/campaign_intro_loop_smoke.gd"
## Fresh ordinary campaign start in an isolated profile; no gameplay-state injection.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _run() -> void:
 if not ISOLATION.require_isolated_user_data(): return
 _configure_entry()
 START.request_start(self,"campaign","new")
 _flow=FLOW.instantiate(); root.add_child(_flow)
 await process_frame
 _screen=_flow.get_node_or_null("HomebaseScreen"); _runtime=_flow.get("_singleplayer_runtime")
 if not _check(is_instance_valid(_screen) and is_instance_valid(_runtime),"new campaign enters actual home with runtime owners"):
  print("P6_NEW_HOME start_error=",root.get_meta("campaign_start_error","")); await _finish(); return
 print("P6_NEW_HOME snapshot=",_screen.call("get_operations_snapshot").get("selected_craft",{}))
 var save: Dictionary=_flow.get("_campaign_start").call("save_home_checkpoint",_flow,_runtime,true)
 print("P6_NEW_HOME save_ok=",save.get("ok",false)," reason=",save.get("reason",""))
 _check(save.get("ok",false),"new actual home writes checkpoint")
 _check(STORE.load_checkpoint().get("ok",false),"new home checkpoint loads through real store")
 await _finish()
func _finish() -> void:
 print("P6_NEW_HOME failures=",_failed)
 if is_instance_valid(_flow): _flow.queue_free()
 await process_frame
 quit(1 if _failed else 0)

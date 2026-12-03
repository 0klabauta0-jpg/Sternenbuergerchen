extends "res://scripts/tests/review_p6_continue_home_probe.gd"
func _run() -> void:
 if not ISOLATION.require_isolated_user_data(): return
 if not _check(STORE.load_checkpoint().get("ok",false),"fresh actual home file loads"): await _finish(); return
 START.request_start(self,"campaign","continue")
 _flow=FLOW.instantiate(); root.add_child(_flow)
 await process_frame
 _runtime=_flow.get("_singleplayer_runtime")
 _screen=_flow.get_node_or_null("HomebaseScreen")
 if not _check(is_instance_valid(_runtime) and is_instance_valid(_screen),"fresh home continues with real screen and owner"):
  print("P6_PROVISION start_error=",root.get_meta("campaign_start_error","")); await _finish(); return
 print("P6_PROVISION before=",_supply().get("inventory",{}))
 var result: Dictionary=_screen.call("request_operation","campaign_fabricate",{"blueprint_id":"mining_tool"})
 print("P6_PROVISION fabricate=",result)
 print("P6_PROVISION after=",_supply().get("inventory",{}))
 await _finish()

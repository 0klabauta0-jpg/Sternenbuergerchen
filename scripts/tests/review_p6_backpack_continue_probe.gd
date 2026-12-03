extends "res://scripts/tests/review_p6_continue_home_probe.gd"
func _run() -> void:
 if not ISOLATION.require_isolated_user_data(): return
 if not _check(STORE.load_checkpoint().get("ok",false),"purchased equipment file exists from prior process"): await _finish(); return
 START.request_start(self,"campaign","continue")
 _flow=FLOW.instantiate(); root.add_child(_flow); await process_frame
 _runtime=_flow.get("_singleplayer_runtime")
 if not _check(is_instance_valid(_runtime),"purchased equipment checkpoint continues in new process"): await _finish(); return
 var bag: Dictionary=Dictionary(_runtime.call("get_snapshot").supply.inventory.get("unit:campaign_leader:backpack",{}))
 _check(int(bag.get("capacity",0))>0,"purchased and equipped backpack survives process Continue")
 print("P6_BACKPACK_CONTINUE bag=",bag," failures=",_failed)
 await _finish()

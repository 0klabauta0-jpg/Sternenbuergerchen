extends SceneTree
## Second writer process used only by the isolated interleave verifier.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
func _init()->void:call_deferred("run")
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:RefCounted=flow.get("_campaign_start")
 if not is_instance_valid(runtime) or not String(start.get("error_message")).is_empty():quit(2);return
 var refuel:Dictionary=flow.get_node("HomebaseScreen").call("request_operation","refuel",{"craft_id":"dropship_1","amount":1.0})
 if not refuel.get("ok",false):print("WRITER_B_REFUEL_FAILED ",refuel);quit(1);return
 var saved:Dictionary=start.save_home_checkpoint(flow,runtime,true)
 print("WRITER_B_RESULT ",saved.get("ok",false)," ",saved.get("written_version","")," ",saved.get("reason",""))
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame
 quit(0 if saved.get("ok",false) else 1)

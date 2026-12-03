extends SceneTree
## Continue the V4 home produced by the real Polisar return in a fresh process.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 var hashes:Array=[]
 for p in OLD:hashes.append(FileAccess.get_sha256(p))
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 if not is_instance_valid(runtime) or config==null or not String(config.get("error_message")).is_empty():quit(2);return
 var state:Dictionary=flow.call("get_singleplayer_snapshot")
 check(String(state.get("campaign",{}).get("jobs",{}).get("satellite_recovery",{}).get("status",""))=="completed","actual satellite upload survives fresh process")
 var available:Dictionary=runtime.get("_campaign").get_job_availability()
 check(bool(Dictionary(available.get("outpost_recovery",{})).get("can_accept",false)),"actual upload unlocks next outpost job")
 check(state.get("space_travel",{}).get("phase","")=="grounded" and runtime.get("_travel").get_system_version()==4,"original V4 ship is grounded")
 var people:Array=runtime.call("get_base_personnel_runtime").call("get_snapshot").get("units",[])
 var ids:Array=[]
 for person:Dictionary in people:ids.append(String(person.get("unit_id","")))
 ids.sort();check(ids==["campaign_leader","campaign_pilot"],"same original crew survives")
 check(int(state.get("supply",{}).get("credits",0))==650,"real upload reward persists once")
 check(not FileAccess.file_exists(SLOT.ACTIVE_PATH),"no obsolete mission resumed")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==hashes and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"introduction and home files unchanged by continue")
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame;await process_frame
 print("V4_POLISA_HOME_CONTINUE %d/%d"%[passed,failed]);quit(1 if failed else 0)
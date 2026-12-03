extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var contract:Variant=load("res://scripts/meta/game_start_contract.gd")
 var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_real_start_expected.json"))
 if not expected is Dictionary:quit(2);return
 var request:Dictionary=contract.call("request_v4_solo_experimental",self,"continue")
 check(request.get("ok",false),"V4 continue request accepted")
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 check(config!=null and String(config.get("error_message")).is_empty() and is_instance_valid(runtime),"real continue flow initializes")
 if is_instance_valid(runtime):
  check(runtime.get("_travel").get_system_version()==4,"continued real runtime retains V4")
  check(String(flow.get_meta("singleplayer_bootstrap_craft_id"))==String(expected.craft),"ship identity survives process restart")
  check(String(config.get("campaign_run_id"))==String(expected.run),"campaign run survives restart")
  check(runtime.call("get_space_travel_snapshot").get("bodies",{}).has("blankenstein"),"continued system contains Blankenstein")
  check(FileAccess.get_sha256(SLOT.HOME_PATH)==String(expected.v4_hash),"continue did not rewrite V4 home")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==expected.old,"old introduction files remain byte-identical")
 flow.queue_free();await process_frame;await process_frame
 print("V4_SOLO_CONTINUE %d/%d"%[passed,failed]);quit(1 if failed else 0)

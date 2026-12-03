extends SceneTree
## Fresh process: continue the physically completed V4 Benit home save.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const OLD=["checkpoint_v1.json","active_checkpoint_v1.json","pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_CHIP_HOME_COPY")!="1":quit(2);return
 var source:=OS.get_environment("SB_CHIP_SOURCE_USER")
 if source.is_empty():quit(2);return
 var hashes:Array=[]
 for name in OLD:
  var current:String="user://campaigns/introduction/"+String(name)
  var original:=source.path_join("campaigns/introduction/"+name)
  var hash:=FileAccess.get_sha256(current)
  hashes.append(hash)
  check(not hash.is_empty() and hash==FileAccess.get_sha256(original),"original introduction bytes preserved: "+name)
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 if not is_instance_valid(runtime) or config==null or not String(config.get("error_message")).is_empty():quit(2);return
 var state:Dictionary=flow.call("get_singleplayer_snapshot")
 var job:Dictionary=state.get("campaign",{}).get("jobs",{}).get("outpost_chip_recovery",{})
 check(String(job.get("status",""))=="completed","real uploaded chip mission survives fresh continue")
 var supply:Dictionary=runtime.get("_supply").export_state()
 var receipt:Dictionary=supply.get("reward_receipts",{}).get("outpost_chip_recovery:completed",{})
 check(int(supply.get("credits",0))==972 and int(receipt.get("reward",{}).get("credits",0))==250 and receipt.get("runtime_verified",false),"paid refuel and verified 250-credit chip reward survive")
 check(String(receipt.get("reward",{}).get("blueprint_id",""))=="assault_rifle","assault rifle blueprint receipt survives")
 check(int(supply.get("inventory",{}).get("craft:dropship_1",{}).get("items",{}).get("c_benit_crate",0))==0,"delivered crate is no longer aboard")
 var availability:Dictionary=runtime.get("_campaign").get_job_availability()
 check(bool(Dictionary(availability.get("buccaneer_rescue",{})).get("can_accept",false)),"next Buccaneer rescue job is available")
 var operations:Dictionary=flow.get_node("HomebaseScreen").call("get_operations_snapshot")
 var craft:Dictionary=operations.get("selected_craft",{})
 var members:Array=[]
 for team:Dictionary in Array(operations.get("fireteams",[])):
  if String(team.get("id",""))=="ft1":
   for member:Dictionary in Array(team.get("members",[])):members.append(String(member.get("id","")))
 members.sort()
 check(members==["campaign_leader","campaign_outpost_recruit","campaign_pilot"],"actual three-person ft1 assignment survives")
 check(String(craft.get("id",""))=="dropship_1" and String(craft.get("pilot_id",""))=="campaign_leader","original ship and replacement pilot binding survive")
 var people:Array=runtime.call("get_base_personnel_runtime").call("get_snapshot").get("units",[])
 var ids:Array=[]
 for person:Dictionary in people:ids.append(String(person.get("unit_id","")))
 ids.sort();check(ids==["campaign_leader","campaign_outpost_recruit","campaign_pilot"],"all original crew and recruit are present at home")
 check(state.get("space_travel",{}).get("phase","")=="grounded" and runtime.get("_travel").get_system_version()==4,"original V4 ship remains grounded")
 check(not FileAccess.file_exists(SLOT.ACTIVE_PATH),"no obsolete mission resumed")
 var loaded:Dictionary=SLOT.load_candidate()
 var wounded:=false
 for person:Dictionary in Array(loaded.get("candidate",{}).get("payload",{}).get("roster",[])):
  if String(person.get("unit_id",""))=="campaign_pilot" and String(person.get("availability_status",""))=="wounded":wounded=true
 check(wounded,"saved original pilot remains wounded, not reported lost")
 var after:Array=[]
 for name in OLD:after.append(FileAccess.get_sha256("user://campaigns/introduction/"+name))
 check(after==hashes and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"continue does not rewrite introduction or home save")
 print("CHIP_HOME_CONTINUE_DETAIL craft=",craft," members=",members," people=",ids," receipt=",receipt)
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame;await process_frame
 print("V4_CHIP_HOME_CONTINUE %d/%d"%[passed,failed]);quit(1 if failed else 0)

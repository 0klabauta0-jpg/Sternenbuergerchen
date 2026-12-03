extends SceneTree
## Ordinary service operation on a copy of the real 1/100 rescue save.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
var passed:=0
var failed:=0
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 var verify:=OS.get_environment("SB_REPAIR_VERIFY_ONLY")=="1"
 var intro:=FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")
 var before_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:RefCounted=flow.get("_campaign_start")
 if not is_instance_valid(runtime) or not String(start.get("error_message")).is_empty():quit(2);return
 var combat:RefCounted=runtime.get("_simulation").get("_space_combat_state")
 var before:Dictionary=combat.get_ground_ship_systems("dropship_1")
 if verify:
  check(before.get("state",{}).get("hull")==100.0,"fresh Continue retains actual repaired hull")
  check(FileAccess.get_sha256(SLOT.HOME_PATH)==before_hash,"fresh Continue leaves home bytes unchanged")
 else:
  if before.get("state",{}).get("hull")!=1.0:quit(2);return
  var selected:Dictionary=flow.call("select_location_view_craft","homebase","dropship_1")
  var services:Node=flow.get("_singleplayer_services")
  services.call("refresh")
  var repair_button:Button=services.get("_repair")
  check(selected.get("ok",false) and is_instance_valid(repair_button) and not repair_button.disabled,"ordinary service view enables repair for actual ship")
  if is_instance_valid(repair_button) and not repair_button.disabled:repair_button.pressed.emit()
  var after:Dictionary=combat.get_ground_ship_systems("dropship_1")
  check(after.get("state",{}).get("hull")==100.0 and after.get("state",{}).get("shield")==before.state.shield and after.get("cooldowns")==before.cooldowns,"service repairs hull without refilling other systems")
  if after.get("state",{}).get("hull")==100.0:
   var saved:Dictionary=start.save_home_checkpoint(flow,runtime,true)
   check(saved.get("ok",false),"normal Home3 save accepts repaired state")
   var loaded:Dictionary=SLOT.load_candidate()
   check(loaded.get("ok",false) and loaded.candidate.ship_systems.ships.dropship_1.state.hull==100.0,"saved file contains repaired hull")
 check(FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")==intro,"Introduction file remains unchanged")
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame;await process_frame
 print("V4_HOME3_REPAIR %d/%d"%[passed,failed]);quit(1 if failed else 0)

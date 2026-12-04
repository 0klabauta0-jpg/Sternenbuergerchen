extends SceneTree
## Restart the actual physically returned V4 home in a disposable profile copy.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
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
 var initial:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
 if not initial.get("ok",false) or FileAccess.file_exists(SLOT.ACTIVE_PATH):quit(2);return
 var body:Dictionary=initial.payload
 var active_hash:String=String(body.get("retired_active_checkpoint_sha256",""))
 var archive:=SLOT.ACTIVE_PATH.trim_suffix(".json")+".retired-"+active_hash+".json"
 if active_hash.length()!=64 or not FileAccess.file_exists(archive) or FileAccess.get_sha256(archive)!=active_hash:quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var old:Array=[]
 for p in OLD:old.append(FileAccess.get_sha256(p))
 if OS.get_environment("SB_HOME_ARCHIVE_REPLAY")=="1":
  var source:=FileAccess.get_file_as_bytes(archive)
  var replay:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE);replay.store_buffer(source);replay.close()
 check(START.request_v4_solo_experimental(self,"continue").get("ok",false),"V4 home continue requested")
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 check(config!=null and String(config.get("error_message")).is_empty() and is_instance_valid(runtime),"actual V4 home continues")
 if is_instance_valid(runtime) and config!=null:
  var snapshot:Dictionary=flow.call("get_singleplayer_snapshot")
  check(not config.get("active_restore_in_progress") and not is_instance_valid(flow.get("_active_mission")),"retired active mission is not resumed")
  check(runtime.get("_travel").get_system_version()==4 and snapshot.get("space_travel",{}).get("phase")=="grounded","same V4 craft is grounded at home")
  check(String(config.get("campaign_run_id"))==String(body.campaign_run_id),"campaign identity survives home restart")
  check(snapshot.get("campaign",{}).get("jobs",{}).get("satellite_recovery",{}).get("status")=="pending_upload","physically completed mission remains pending upload")
  var people:Array=runtime.call("get_base_personnel_runtime").call("get_snapshot").get("units",[])
  var ids:Array=[]
  for person in people:ids.append(String(person.get("unit_id","")))
  ids.sort();check(ids==["campaign_leader","campaign_pilot"],"same two personnel restored")
  check(int(snapshot.get("supply",{}).get("credits",0))==int(body.supply.credits),"home credits survive restart")
 check(not FileAccess.file_exists(SLOT.ACTIVE_PATH) and FileAccess.file_exists(archive) and FileAccess.get_sha256(archive)==active_hash,"retired active is archived byte-for-byte")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==old and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"introduction and actual home bytes remain unchanged")
 if is_instance_valid(flow):flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame;await process_frame
 print("V4_ACTIVE_HOME_RESTART %d/%d"%[passed,failed]);quit(1 if failed else 0)

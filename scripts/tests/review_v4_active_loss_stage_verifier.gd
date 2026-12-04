extends SceneTree
## Uses a disposable copy of a real V4 active save; loss result is deliberately synthetic.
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
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_LOSS_COPY")!="1":quit(2);return
 if not FileAccess.file_exists(SLOT.ACTIVE_PATH) or FileAccess.file_exists(SLOT.LOSS_PATH):quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH);var active_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 var old:Array=[]
 for p in OLD:old.append(FileAccess.get_sha256(p))
 var loaded:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
 if not loaded.get("ok",false):quit(2);return
 var credits:int=int(loaded.payload.supply.credits)
 check(START.request_v4_solo_experimental(self,"continue").get("ok",false),"real active continue requested")
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var deadline:=Time.get_ticks_msec()+90000
 while is_instance_valid(flow) and not flow.get_meta("campaign_active_restore_complete",false) and not flow.has_meta("campaign_active_restore_error") and Time.get_ticks_msec()<deadline:await process_frame
 check(is_instance_valid(flow) and flow.get_meta("campaign_active_restore_complete",false),"real active world restored before synthetic loss")
 if not is_instance_valid(flow) or not flow.get_meta("campaign_active_restore_complete",false):
  print("RESTORE_FAILURE ",flow.get_meta("campaign_active_restore_error",{}) if is_instance_valid(flow) else "flow freed")
  quit(1);return
 var identity:Dictionary=flow.get("_active_singleplayer_identity")
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 var active_version:String=config.get("_v4_active_version")
 var probe:Dictionary={"loss_id":"probe","job_id":identity.get("job_id",""),"penalty":{}}
 config.set("_v4_active_version","sha256:"+"0".repeat(64))
 var stale:Dictionary=SLOT.stage_loss(flow,runtime,probe,String(config.get("_v4_home_version")))
 config.set("_v4_active_version",active_version)
 check(stale.get("reason","")=="active_checkpoint_changed" and not FileAccess.file_exists(SLOT.LOSS_PATH) and FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_hash,"stale active owner version cannot stage loss")
 probe.job_id="foreign_job"
 var foreign:Dictionary=SLOT.stage_loss(flow,runtime,probe,String(config.get("_v4_home_version")))
 check(foreign.get("reason","")=="active_identity_mismatch" and not FileAccess.file_exists(SLOT.LOSS_PATH) and FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_hash,"foreign job cannot retire active save")
 var outcome:Dictionary={"result":"defeat","mission_outcome":"defeat","casualty_total_loss":true,"job_id":identity.get("job_id",""),"team_states":[{"unit_id":"campaign_leader","vital_state":"down","health_points":0,"was_downed":true},{"unit_id":"campaign_pilot","vital_state":"fit","health_points":100}]}
 var penalty:Dictionary=flow.call("_stage_total_loss_penalty",outcome)
 check(not penalty.is_empty() and not String(penalty.get("loss_id","")).is_empty(),"loss receipt stages beside existing active save")
 var pending:Dictionary=STORE.load_pending_total_loss(SLOT.LOSS_PATH,SLOT.HOME_PATH)
 check(pending.get("ok",false) and pending.get("matches_checkpoint",false) and pending.get("record",{}).get("retired_active_sha256")==active_hash,"loss receipt binds exact active artifact")
 var archived:=SLOT.ACTIVE_PATH.trim_suffix(".json")+".retired-"+active_hash+".json"
 check(not FileAccess.file_exists(SLOT.ACTIVE_PATH) and FileAccess.file_exists(archived) and FileAccess.get_sha256(archived)==active_hash,"original active file safely archived")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==old and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"old introduction and V4 home remain byte-identical")
 if not penalty.is_empty():
  var receipt:=FileAccess.open("user://v4_active_loss_expected.json",FileAccess.WRITE)
  receipt.store_string(JSON.stringify({"credits":credits,"fee":int(penalty.get("rescue_fee",0)),"old":old,"archived":archived,"active_hash":active_hash}));receipt.close()
 flow.process_mode=Node.PROCESS_MODE_DISABLED
 flow.queue_free();await process_frame;await process_frame
 print("V4_ACTIVE_LOSS_STAGE %d/%d"%[passed,failed]);quit(1 if failed else 0)

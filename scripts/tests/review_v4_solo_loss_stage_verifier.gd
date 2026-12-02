extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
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
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OLD[0]).get_base_dir())
 var source:=FileAccess.get_file_as_bytes("res://scripts/tests/fixtures/main_639a49d65_checkpoint.json")
 var f:=FileAccess.open(OLD[0],FileAccess.WRITE);f.store_buffer(source);f.close()
 for i in [1,2]:
  f=FileAccess.open(OLD[i],FileAccess.WRITE);f.store_string("old-slot-loss-sentinel-"+str(i));f.close()
 var before:Array=[]
 for p in OLD:before.append(FileAccess.get_sha256(p))
 check(START.request_v4_solo_experimental(self,"new").get("ok",false),"V4 new request accepted")
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 check(is_instance_valid(runtime) and runtime.get("_travel").get_system_version()==4 and FileAccess.file_exists(SLOT.HOME_PATH),"real V4 flow and initial bound home ready")
 var result:Dictionary={"result":"defeat","mission_outcome":"defeat","casualty_total_loss":true,"job_id":"satellite_recovery","team_states":[{"unit_id":"campaign_leader","vital_state":"down","health_points":0,"was_downed":true},{"unit_id":"campaign_pilot","vital_state":"fit","health_points":100}]}
 var sim:Node=runtime.get("_simulation")
 var fleet:Variant=sim.get("_singleplayer_space_travel_owner")
 sim.set("_singleplayer_space_travel_owner",null)
 var rejected:Dictionary=flow.call("_stage_total_loss_penalty",result)
 check(rejected.is_empty() and not FileAccess.file_exists(SLOT.LOSS_PATH),"mismatched simulation owner cannot access V4 loss slot")
 sim.set("_singleplayer_space_travel_owner",fleet)
 var first:Dictionary=flow.call("_stage_total_loss_penalty",result)
 check(not first.is_empty() and not String(first.get("loss_id","")).is_empty(),"V4 loss returns a real id and penalty")
 var record:Dictionary=STORE.load_pending_total_loss(SLOT.LOSS_PATH,SLOT.HOME_PATH)
 check(record.get("ok",false) and record.get("matches_checkpoint",false) and String(record.get("record",{}).get("loss_id",""))==String(first.get("loss_id","")),"V4 loss is bound to exact V4 home")
 var before_loss:=FileAccess.get_sha256(SLOT.LOSS_PATH) if FileAccess.file_exists(SLOT.LOSS_PATH) else "missing"
 var repeat:Dictionary=flow.call("_stage_total_loss_penalty",result)
 check(not first.is_empty() and String(repeat.get("loss_id",""))==String(first.get("loss_id","")) and int(repeat.get("rescue_fee",-1))==int(first.get("rescue_fee",-2)) and is_equal_approx(float(repeat.get("morale_delta",0.0)),float(first.get("morale_delta",1.0))) and repeat.get("wounded",[]).size()==first.get("wounded",[]).size() and FileAccess.file_exists(SLOT.LOSS_PATH) and FileAccess.get_sha256(SLOT.LOSS_PATH)==before_loss,"duplicate loss reuses the same bytes and penalty")
 var loss_bytes:=FileAccess.get_file_as_bytes(SLOT.LOSS_PATH)
 var backup:=FileAccess.open("user://v4_loss_receipt_backup",FileAccess.WRITE);backup.store_buffer(loss_bytes);backup.close()
 var broken:Dictionary=record.record.duplicate(true);broken.penalty.rescue_fee="invalid"
 var broken_file:=FileAccess.open(SLOT.LOSS_PATH,FileAccess.WRITE);broken_file.store_string(JSON.stringify(broken));broken_file.close()
 var broken_hash:=FileAccess.get_sha256(SLOT.LOSS_PATH)
 check(not SLOT.load_candidate().get("ok",false) and FileAccess.get_sha256(SLOT.LOSS_PATH)==broken_hash,"malformed loss is rejected without modifying it")
 var restore_file:=FileAccess.open(SLOT.LOSS_PATH,FileAccess.WRITE);restore_file.store_buffer(loss_bytes);restore_file.close()
 var before_home:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
 var data:Dictionary={"home":FileAccess.get_sha256(SLOT.HOME_PATH),"old":before,"loss":before_loss,"fee":int(first.get("rescue_fee",0)),"credits":int(before_home.get("payload",{}).get("supply",{}).get("credits",0))}
 var expected_file:=FileAccess.open("user://v4_loss_expected.json",FileAccess.WRITE);expected_file.store_string(JSON.stringify(data));expected_file.close()
 check(SLOT.load_candidate().get("ok",false),"V4 home and bound loss accepted for safe restore")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==before,"V2 introduction files remain byte-identical")
 flow.queue_free();await process_frame;await process_frame
 print("V4_LOSS_STAGE %d/%d"%[passed,failed]);quit(1 if failed else 0)

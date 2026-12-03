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
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OLD[0]).get_base_dir())
 var source:=FileAccess.get_file_as_bytes("res://scripts/tests/fixtures/main_639a49d65_checkpoint.json")
 var f:=FileAccess.open(OLD[0],FileAccess.WRITE);f.store_buffer(source);f.close()
 for i in [1,2]:
  f=FileAccess.open(OLD[i],FileAccess.WRITE);f.store_string("old-slot-sentinel-"+str(i));f.close()
 var hashes:Array=[]
 for p in OLD:hashes.append(FileAccess.get_sha256(p))
 if not contract.has_method("request_v4_solo_experimental"):
  check(false,"explicit isolated V4 solo start exists")
  print("V4_SOLO_START %d/%d"%[passed,failed]);quit(1);return
 var request:Dictionary=contract.call("request_v4_solo_experimental",self,"new")
 check(request.get("ok",false),"explicit V4 start accepted")
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 check(config!=null and String(config.get("error_message")).is_empty() and is_instance_valid(runtime),"real campaign flow initializes")
 if is_instance_valid(runtime):
  var fleet:Variant=runtime.get("_travel")
  check(fleet!=null and fleet.get_system_version()==4,"real runtime owns V4 fleet")
  var active_scope:Variant=load("res://scripts/meta/campaign_active_home_scope.gd")
  check(active_scope!=null,"active home scope exists")
  if active_scope!=null:
   var bound:Dictionary=active_scope.for_runtime(flow,runtime)
   check(bound.get("ok",false) and bound.get("version")==4 and bound.get("home_path")==SLOT.HOME_PATH,"real V4 owner selects only V4 home")
   var sim:Node=runtime.get("_simulation");var previous:Variant=sim.get("_singleplayer_space_travel_owner")
   sim.set("_singleplayer_space_travel_owner",null)
   check(not active_scope.for_runtime(flow,runtime).get("ok",false),"mismatched runtime cannot select V4 home")
   sim.set("_singleplayer_space_travel_owner",previous)
  var state:Dictionary=runtime.call("get_space_travel_snapshot")
  check(state.get("bodies",{}).has_all(["blankenstein","dyros","vada","tarin"]),"actual travel snapshot contains Blankenstein and moons")
  var saved:Dictionary=SLOT.load_candidate()
  check(saved.get("ok",false) and saved.get("candidate",{}).get("version")==4,"new campaign persisted bound V4 home")
  var explicit:Dictionary=config.save_home_checkpoint(flow,runtime,true)
  check(explicit.get("ok",false),"explicit home save remains V4-bound")
  saved=SLOT.load_candidate()
  check(saved.get("ok",false),"explicit V4 home remains loadable")
  var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
  check(SLOT.prepare_new().get("reason","")=="v4_slot_not_empty" and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"new V4 refuses to overwrite an existing V4 home")
  check(not config.save_active_checkpoint(flow,runtime,true).get("ok",false) and not FileAccess.file_exists(SLOT.ACTIVE_PATH),"V4 active save without a mission leaves the slot empty")
  var out:=FileAccess.open("user://v4_real_start_expected.json",FileAccess.WRITE)
  out.store_string(JSON.stringify({"old":hashes,"v4_hash":FileAccess.get_sha256(SLOT.HOME_PATH),"craft":String(flow.get_meta("singleplayer_bootstrap_craft_id")),"run":String(config.get("campaign_run_id"))}));out.close()
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==hashes,"old home, active and pending remain byte-identical")
 flow.queue_free();await process_frame;await process_frame
 print("V4_SOLO_START %d/%d"%[passed,failed]);quit(1 if failed else 0)

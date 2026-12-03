extends SceneTree
## Process restart against the unchanged active file produced by a real V4 flight.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const BOOT=preload("res://scripts/mission/campaign_active_bootstrap_validation.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const CODEC=preload("res://scripts/mission/checkpoint_value_codec.gd")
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
 var active_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var lease:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
 if not lease.get("ok",false):quit(2);return
 var loaded:Dictionary=ACTIVE._load_v4_solo_prelocked(Callable(BOOT,"validate_v4"),lease.handle)
 var released:=LOCK.release_guarded(lease.handle)
 if not released or not loaded.get("ok",false):quit(2);return
 var saved:Dictionary=loaded.payload.components
 check(START.request_v4_solo_experimental(self,"continue").get("ok",false),"V4 active continue requested")
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var config:Variant=flow.get("_campaign_start")
 if config==null or not String(config.get("error_message")).is_empty():
  check(false,"V4 active start accepted (%s)"%String(config.get("error_message") if config!=null else "no campaign owner"))
  if is_instance_valid(flow):flow.queue_free();await process_frame
  print("V4_ACTIVE_CONTINUE %d/%d"%[passed,failed]);quit(1);return
 var deadline:=Time.get_ticks_msec()+90000
 while is_instance_valid(flow) and not flow.get_meta("campaign_active_restore_complete",false) and not flow.has_meta("campaign_active_restore_error") and Time.get_ticks_msec()<deadline:await process_frame
 check(is_instance_valid(flow) and flow.get_meta("campaign_active_restore_complete",false),"real active scene and world published")
 if is_instance_valid(flow) and flow.get_meta("campaign_active_restore_complete",false):
  var mission:Node=flow.get("_active_mission");var runtime:Node=flow.get("_singleplayer_runtime")
  var state:Dictionary=flow.call("get_singleplayer_snapshot")
  check(is_instance_valid(mission) and mission.get_meta("location_id","")==saved.identity.location_id,"same destination scene restored")
  check(runtime.get("_travel").get_system_version()==4 and state.get("space_travel",{}).get("phase")=="surface","same V4 craft remains on mission surface")
  check(String(config.get("campaign_run_id"))==String(saved.campaign_run_id),"campaign run identity restored")
  var supply:Dictionary=runtime.get("_supply").export_state()
  check(int(supply.get("credits",0))==int(saved.supply.credits) and CODEC.equal_json_values(supply.get("fuel_by_craft_id",{}),saved.supply.fuel_by_craft_id),"credits and ship fuel restored")
  var elapsed:float=mission.get_node("CombatLoopDriver").call("_get_duration_seconds")
  check(elapsed>=float(saved.lifecycle.elapsed_msec)/1000.0-0.1 and elapsed<float(saved.lifecycle.elapsed_msec)/1000.0+10.0,"mission clock restored")
  var registry:Node=mission.get_node("UnitRegistry")
  for id in saved.actors.actors:
   var expected:Dictionary=CODEC.decode_value(saved.actors.actors[id].payload)
   var person:Node=registry.get_unit(id)
   check(expected.get("ok",false) and is_instance_valid(person) and int(person.call("get_health"))==int(expected.value.vital.health_points) and String(person.call("get_vital_state"))==String(expected.value.vital.state),"same person and health restored: "+id)
   check(expected.get("ok",false) and is_instance_valid(person) and (person as Node2D).global_position.distance_to(Vector2(expected.value.position))<0.5,"same actual position restored: "+id)
 else:
  print("RESTORE_FAILURE ",flow.get_meta("campaign_active_restore_error",{}) if is_instance_valid(flow) else "flow freed")
 var old_ok:=true
 for i in range(OLD.size()):old_ok=old_ok and FileAccess.get_sha256(OLD[i])==("isolated-old-sentinel-"+str(i)).sha256_text()
 check(old_ok and FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_hash and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"restart preserves introduction, active and home bytes")
 if is_instance_valid(flow) and flow.get_meta("campaign_active_restore_complete",false):
  var transaction=load("res://scripts/mission/campaign_active_world_transaction.gd")
  var runtime:Node=flow.get("_singleplayer_runtime")
  var prior_pending:Variant=config.get("active_pending")
  config.set("active_pending",saved)
  config.set("active_restore_in_progress",true)
  var expected_version:String=config.get("_v4_active_version")
  var blocking:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
  if blocking.get("ok",false):
   var valid:Dictionary=transaction._validate_restore_guard(config,saved,blocking.handle,runtime)
   check(valid.get("ok",false),"V4 restore guard accepts actual owner and file")
   var intro_lease:Dictionary=LOCK.acquire_guarded(OLD)
   if intro_lease.get("ok",false):
    check(transaction._validate_restore_guard(config,saved,blocking.handle,runtime).get("ok",false),"introduction lease is independent of V4")
    check(not transaction._validate_restore_guard(config,saved,intro_lease.handle,runtime).get("ok",false),"introduction lease cannot authorize V4")
    LOCK.release_guarded(intro_lease.handle)
   else:
    check(false,"introduction lease independent from V4")
   config.set("_v4_active_version","sha256:"+"0".repeat(64))
   var stale:Dictionary=transaction._validate_restore_guard(config,saved,blocking.handle,runtime)
   config.set("_v4_active_version",expected_version)
   check(not stale.get("ok",false),"stale active version cannot publish owner state")
   var contested:Dictionary=transaction.commit({"adapter":runtime},saved)
   check(not contested.get("ok",false),"competing lease blocks owner publication")
   LOCK.release_guarded(blocking.handle)
   var intro_again:Dictionary=LOCK.acquire_guarded(OLD)
   if intro_again.get("ok",false):
    var incomplete:Dictionary={"adapter":runtime,"data_sha256":JSON.stringify(saved,"",true,true).sha256_text()}
    var refused:Dictionary=transaction.commit(incomplete,saved)
    check(refused.get("reason","")=="campaign_candidate_stale","V4 commit reaches sealed validation while introduction lease is held")
    LOCK.release_guarded(intro_again.handle)
   else:
    check(false,"introduction lease held for V4 commit check")
  else:
   check(false,"V4 restore guard test lease acquired")
  config.set("active_pending",prior_pending)
  config.set("active_restore_in_progress",false)
  var resaved:Dictionary=config.save_active_checkpoint(flow,runtime,true)
  var save_deadline:=Time.get_ticks_msec()+30000
  while not resaved.get("ok",false) and Time.get_ticks_msec()<save_deadline and String(resaved.get("reason","")) in ["checkpoint_pending_work","checkpoint_clock_unsynced","checkpoint_pending_setup","mission_lifecycle_busy","mission_movement_pending","transport_transition_pending"]:
   await create_timer(0.1).timeout
   resaved=config.save_active_checkpoint(flow,runtime,true)
  check(resaved.get("ok",false),"restored mission can be saved again (%s)"%String(resaved.get("reason","")))
  if resaved.get("ok",false):
   var verify_lease:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
   var verified:Dictionary=ACTIVE._load_v4_solo_prelocked(Callable(BOOT,"validate_v4"),verify_lease.handle) if verify_lease.get("ok",false) else {}
   check(verify_lease.get("ok",false) and verified.get("ok",false) and String(config.get("_v4_active_version"))==String(verified.get("written_version","")),"resaved active file validates and advances owner version")
   if verify_lease.get("ok",false):LOCK.release_guarded(verify_lease.handle)
  check(FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"resave leaves V4 home untouched")
 if is_instance_valid(flow):flow.queue_free();await process_frame;await process_frame
 print("V4_ACTIVE_CONTINUE %d/%d"%[passed,failed]);quit(1 if failed else 0)

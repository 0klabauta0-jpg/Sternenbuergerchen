extends SceneTree
## Security fixture only: real V4 owners in an isolated copied profile; no
## campaign file is written. Controlled synchronous owner swaps are negative cases.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const COMBAT=preload("res://scripts/core/space_combat_state.gd")
const PREPARED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")
const TX=preload("res://scripts/meta/campaign_v4_home3_transaction.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
class SwappingStart extends "res://scripts/meta/campaign_start_configuration.gd":
 var calls:=0
 var mode:=""
 var replacement:RefCounted
 var assembly_calls:=0
 func _assemble_home_checkpoint(flow:Node,runtime:Node,payload:Dictionary)->Dictionary:
  var result:Dictionary=super._assemble_home_checkpoint(flow,runtime,payload)
  assembly_calls+=1
  if assembly_calls==1 and result.get("ok",false) and mode=="assembly_combat":runtime.get("_simulation").set("_space_combat_state",replacement)
  return result
 func get_home_checkpoint_guard(flow:Node,runtime:Node)->Dictionary:
  var result:Dictionary=super.get_home_checkpoint_guard(flow,runtime)
  calls+=1
  if calls==1 and result.get("ok",false) and mode=="run_early":campaign_run_id="changed"
  if calls==2 and result.get("ok",false):
   if mode=="start":flow.set("_campaign_start",replacement)
   elif mode=="combat":runtime.get("_simulation").set("_space_combat_state",replacement)
   elif mode=="run":campaign_run_id="changed"
   elif mode=="cargo":flow.get("_selected_aircraft_cargo_by_craft")["foreign"]={"test":1}
  return result
var passed:=0
var failed:=0
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 var paths:=[SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH,"user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
 var before:Array=[]
 for path in paths:before.append(FileAccess.get_sha256(path))
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:RefCounted=flow.get("_campaign_start")
 var simulation:Node=runtime.get("_simulation")
 var combat:RefCounted=simulation.get("_space_combat_state")
 var baseline:Dictionary=start.capture_bound_home_systems_candidate(flow,runtime)
 check(baseline.get("ok",false),"real V4 owners produce schema-3 candidate")
 var v4_paths:=[SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]
 var version:String=start.get("_v4_home_version")
 check(TX.prepare_held(flow,runtime,version,RefCounted.new()).get("reason","")=="checkpoint_lock_scope_invalid","foreign lease cannot prepare V4 home")
 var lease:Dictionary=LOCK.acquire_guarded(v4_paths)
 check(lease.get("ok",false),"real V4 slot lease acquired")
 if lease.get("ok",false):
  var foreign_start:=SwappingStart.new()
  foreign_start.entry=start.entry.duplicate(true);foreign_start.campaign_run_id=start.campaign_run_id
  foreign_start._system_version=4;foreign_start._v4_home_version=version
  flow.set("_campaign_start",foreign_start)
  check(TX.prepare_held(flow,runtime,version,lease.handle).get("reason","")=="home_owner_mismatch","foreign scripted start cannot use V4 lease")
  flow.set("_campaign_start",start)
  var transaction:Dictionary=TX.prepare_held(flow,runtime,version,lease.handle)
  check(transaction.get("ok",false),"real V4 lease prepares home candidate")
  if transaction.get("ok",false):
   check(TX.validate_held(transaction.prepared,lease.handle).get("ok",false),"lease and owner-bound home candidate revalidate")
   var atomic_lock:=ATOMIC.lock_path_for(SLOT.HOME_PATH)
   if DirAccess.make_dir_absolute(atomic_lock)!=OK:quit(2);return
   var locked_validation:Dictionary=TX.validate_held(transaction.prepared,lease.handle)
   check(locked_validation.get("reason","")=="checkpoint_write_locked" and locked_validation.get("retain_lock",false),"existing atomic lock preserves retain-lock during validation")
   var locked_prepare:Dictionary=TX.prepare_held(flow,runtime,version,lease.handle)
   check(locked_prepare.get("reason","")=="checkpoint_write_locked" and locked_prepare.get("retain_lock",false),"existing atomic lock preserves retain-lock during preparation")
   if DirAccess.remove_absolute(atomic_lock)!=OK:quit(2);return
   var saw_late:=false
   for delay_ms in [1,3,7,15,30,60,100]:
    var worker:=Thread.new()
    var start_error:=worker.start(func():
     OS.delay_msec(delay_ms)
     return DirAccess.make_dir_absolute(atomic_lock))
    if start_error!=OK:quit(2);return
    var raced:Dictionary=TX.validate_held(transaction.prepared,lease.handle)
    var create_error:int=worker.wait_to_finish()
    if create_error!=OK:quit(2);return
    if raced.get("guard_stage","")=="after" and raced.get("reason","")=="checkpoint_write_locked" and raced.get("retain_lock",false):saw_late=true
    if DirAccess.remove_absolute(atomic_lock)!=OK:quit(2);return
    if saw_late:break
   check(saw_late,"atomic lock appearing between guards preserves retain-lock")
   var saw_late_prepare:=false
   for delay_ms in [1,3,7,15,30,60,100]:
    var worker:=Thread.new()
    var start_error:=worker.start(func():
     OS.delay_msec(delay_ms)
     return DirAccess.make_dir_absolute(atomic_lock))
    if start_error!=OK:quit(2);return
    var raced:Dictionary=TX.prepare_held(flow,runtime,version,lease.handle)
    var create_error:int=worker.wait_to_finish()
    if create_error!=OK:quit(2);return
    if raced.get("guard_stage","")=="after" and raced.get("reason","")=="checkpoint_write_locked" and raced.get("retain_lock",false):saw_late_prepare=true
    if raced.get("ok",false):TX.release(raced.prepared)
    if DirAccess.remove_absolute(atomic_lock)!=OK:quit(2);return
    if saw_late_prepare:break
   check(saw_late_prepare,"atomic lock during preparation preserves retain-lock at final guard")
   var copy:=FileAccess.get_file_as_bytes(SLOT.HOME_PATH)
   var foreign_file:=FileAccess.open(SLOT.HOME_PATH,FileAccess.WRITE)
   if foreign_file==null:quit(2);return
   foreign_file.store_string("foreign test fixture");foreign_file.close()
   check(not TX.validate_held(transaction.prepared,lease.handle).get("ok",false),"foreign replacement of copied home is rejected")
   var restore_file:=FileAccess.open(SLOT.HOME_PATH,FileAccess.WRITE)
   if restore_file==null:quit(2);return
   restore_file.store_buffer(copy);restore_file.close()
   check(TX.release(transaction.prepared),"stale lease candidate releases its owner handle")
  for foreign_path in [SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]:
   if FileAccess.file_exists(foreign_path):check(false,"companion fixture path must start empty");continue
   var companion_candidate:Dictionary=TX.prepare_held(flow,runtime,version,lease.handle)
   if not companion_candidate.get("ok",false):check(false,"companion test candidate prepares");continue
   var companion_file:=FileAccess.open(foreign_path,FileAccess.WRITE)
   if companion_file==null:quit(2);return
   companion_file.store_string("foreign test fixture");companion_file.close()
   check(not TX.validate_held(companion_candidate.prepared,lease.handle).get("ok",false),"foreign companion invalidates held candidate: "+foreign_path.get_file())
   if DirAccess.remove_absolute(ProjectSettings.globalize_path(foreign_path))!=OK:quit(2);return
   check(TX.release(companion_candidate.prepared),"companion test frees held candidate")
  var lease_candidate:Dictionary=TX.prepare_held(flow,runtime,version,lease.handle)
  check(lease_candidate.get("ok",false),"candidate prepares again on restored copied home")
  check(LOCK.release_guarded(lease.handle),"real V4 lease releases")
  if lease_candidate.get("ok",false):
   check(TX.validate_held(lease_candidate.prepared,lease.handle).get("reason","")=="checkpoint_lock_scope_invalid","released lease invalidates held candidate")
   check(TX.release(lease_candidate.prepared),"released-lease candidate frees owner handle")
 var write_candidate:Dictionary=start.prepare_bound_home_systems_write(flow,runtime)
 check(write_candidate.get("ok",false),"owner-pinned write candidate prepares without touching files")
 if write_candidate.get("ok",false):
  var verified:Dictionary=start.validate_bound_home_systems_write(write_candidate.prepared,flow,runtime)
  check(verified.get("ok",false) and verified.get("payload",{}).get("schema_version")==3,"pinned write candidate revalidates")
  if verified.get("ok",false):
   verified.payload.campaign_run_id="forged"
   check(start.validate_bound_home_systems_write(write_candidate.prepared,flow,runtime).get("payload",{}).get("campaign_run_id")==start.campaign_run_id,"returned write payload is detached")
  simulation.set("_space_combat_state",COMBAT.new())
  check(not start.validate_bound_home_systems_write(write_candidate.prepared,flow,runtime).get("ok",false),"changed combat owner invalidates held write candidate")
  simulation.set("_space_combat_state",combat)
  check(start.release_bound_home_systems_write(write_candidate.prepared),"held write candidate and its child are released")
  check(start.validate_bound_home_systems_write(write_candidate.prepared,flow,runtime).get("reason","")=="home_candidate_unknown","released write handle cannot be reused")
 var cargo_held:Dictionary=start.prepare_bound_home_systems_write(flow,runtime)
 if cargo_held.get("ok",false):
  var held_cargo:Dictionary=flow.get("_selected_aircraft_cargo_by_craft").duplicate(true)
  flow.get("_selected_aircraft_cargo_by_craft")["foreign"]={"test":1}
  check(not start.validate_bound_home_systems_write(cargo_held.prepared,flow,runtime).get("ok",false),"changed cargo invalidates held write candidate")
  flow.set("_selected_aircraft_cargo_by_craft",held_cargo)
  check(start.release_bound_home_systems_write(cargo_held.prepared),"stale held candidate releases its child")
 else:check(false,"second write candidate prepares for stale-data test")
 var foreign:RefCounted=load("res://scripts/meta/campaign_start_configuration.gd").new()
 check(foreign.capture_bound_home_systems_candidate(flow,runtime).get("reason","")=="home_owner_mismatch","foreign start owner refused")
 var cargo_before:Dictionary=flow.get("_selected_aircraft_cargo_by_craft").duplicate(true)
 var candidate_count:int=PREPARED._prepared.size()
 for mode in ["start","combat","run","run_early","cargo","assembly_combat"]:
  var swap:=SwappingStart.new()
  swap.entry=start.entry.duplicate(true);swap.campaign_run_id=start.campaign_run_id
  swap._retired_active_sha256=start._retired_active_sha256;swap._system_version=4;swap.mode=mode
  swap.replacement=start if mode=="start" else COMBAT.new()
  flow.set("_campaign_start",swap)
  var result:Dictionary=swap.capture_bound_home_systems_candidate(flow,runtime)
  flow.set("_campaign_start",start);simulation.set("_space_combat_state",combat)
  flow.set("_selected_aircraft_cargo_by_craft",cargo_before.duplicate(true))
  var sufficient_calls:bool=swap.assembly_calls>=1 if mode=="assembly_combat" else swap.calls>=(1 if mode=="run_early" else 2)
  check(sufficient_calls and not result.get("ok",false),"synchronous %s change invalidates candidate"%mode)
  if mode=="cargo":check(result.get("reason","")=="home_candidate_changed","deep first snapshot exposes later cargo mutation")
 check(PREPARED._prepared.size()==candidate_count,"all failed captures release their temporary candidate handles")
 var after:Array=[]
 for path in paths:after.append(FileAccess.get_sha256(path))
 check(before==after,"Home, Active, Loss and Introduction bytes unchanged")
 flow.queue_free();await process_frame
 print("V4_HOME3_CAPTURE_GUARD %d/%d"%[passed,failed]);quit(1 if failed else 0)

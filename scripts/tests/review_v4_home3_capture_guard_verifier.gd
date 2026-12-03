extends SceneTree
## Security fixture only: real V4 owners in an isolated copied profile; no
## campaign file is written. Controlled synchronous owner swaps are negative cases.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const COMBAT=preload("res://scripts/core/space_combat_state.gd")
const PREPARED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")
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

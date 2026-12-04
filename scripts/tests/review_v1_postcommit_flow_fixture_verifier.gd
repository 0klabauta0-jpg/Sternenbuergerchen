extends SceneTree
## Isolated Flow-level result contract. Synthetic result; no fabricated gameplay.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
class FixtureFlow extends "res://scripts/meta/meta_layer_flow.gd":
 func _ready()->void: pass
class FixtureRuntime extends Node:
 var _simulation:Node
class FailedMenuFlow extends FixtureFlow:
 func _change_scene_checked(_path:String,_context:String="")->Error: return ERR_CANT_CREATE
class QuietFailureFlow extends FixtureFlow:
 var observed:=false
 var interrupted_argument:=true
 func _campaign_load_failed(interrupted_after_publication:bool=false)->void:
  observed=true
  interrupted_argument=interrupted_after_publication
var checks:=0
var failures:=0
func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok: failures+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void: call_deferred("_run")
func _run()->void:
 if not GUARD.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 var before_home:=FileAccess.get_sha256(HOME.DEFAULT_PATH)
 var before_active:=FileAccess.get_sha256(ACTIVE.DEFAULT_PATH)
 var pre=QuietFailureFlow.new()
 root.add_child(pre)
 pre._campaign_start=load("res://scripts/meta/campaign_start_configuration.gd").new()
 var unpublished:=Node.new()
 pre.add_child(unpublished)
 pre._handle_active_restore_commit_failure(unpublished,{"ok":false,"reason":"test_precommit"})
 _check(not pre._campaign_restore_interrupted and unpublished.is_queued_for_deletion(),"precommit failure retains existing cleanup path")
 await process_frame
 _check(pre.observed and not pre.interrupted_argument,"precommit failure does not use postcommit message")
 pre.queue_free()
 var gone=QuietFailureFlow.new()
 root.add_child(gone)
 gone._campaign_start=load("res://scripts/meta/campaign_start_configuration.gd").new()
 var destroyed:Variant=Node.new()
 gone.add_child(destroyed)
 destroyed.free()
 gone._handle_active_restore_commit_failure(destroyed,{"ok":false,"publication_may_have_occurred":true})
 _check(gone._campaign_restore_interrupted and gone._campaign_start.active_restore_in_progress,"already destroyed scene still enters protected postcommit path")
 await process_frame
 _check(gone.observed and gone.interrupted_argument,"destroyed scene retains postcommit result")
 gone.queue_free()
 var no_menu=FailedMenuFlow.new()
 root.add_child(no_menu)
 no_menu._campaign_start=load("res://scripts/meta/campaign_start_configuration.gd").new()
 no_menu._handle_active_restore_commit_failure(null,{"ok":false,"publication_may_have_occurred":true})
 await process_frame
 var failed_feedback:String=String(no_menu.get_meta("campaign_save_feedback",""))
 _check(no_menu.get_meta("campaign_scene_change_error",OK)==ERR_CANT_CREATE and failed_feedback.to_lower().contains("unterbrochen"),"failed menu transition reports interruption and leaves save guard closed")
 _check(no_menu._campaign_start.active_restore_in_progress,"failed menu transition retains save guard")
 no_menu.queue_free()
 var tick_flow=QuietFailureFlow.new()
 root.add_child(tick_flow)
 tick_flow._campaign_start=load("res://scripts/meta/campaign_start_configuration.gd").new()
 var tick_runtime:=FixtureRuntime.new()
 tick_flow.add_child(tick_runtime)
 tick_flow._singleplayer_runtime=tick_runtime
 var home_tick:Node=load("res://scripts/core/simulation_root.gd").new()
 tick_runtime.add_child(home_tick)
 tick_runtime._simulation=home_tick
 var tick_scene:=Node.new()
 tick_flow.add_child(tick_scene)
 tick_flow._active_mission=tick_scene
 var mission_tick:Node=load("res://scripts/core/simulation_root.gd").new()
 tick_scene.add_child(mission_tick)
 for i in 3: await physics_frame
 var home_before:int=home_tick.tick_counter
 var mission_before:int=mission_tick.tick_counter
 _check(home_before>0 and mission_before>0,"both real SimulationRoot instances tick before interruption")
 tick_flow._handle_active_restore_commit_failure(tick_scene,{"ok":false,"publication_may_have_occurred":true})
 for i in 3: await physics_frame
 _check(home_tick.tick_counter==home_before and mission_tick.tick_counter==mission_before,"both real SimulationRoot instances stop ticking after interruption")
 tick_flow.queue_free()
 var flow=FixtureFlow.new()
 flow.name="FlowFixture"
 root.add_child(flow)
 current_scene=flow
 flow._game_start_request={"mode":"campaign"}
 flow._campaign_start=load("res://scripts/meta/campaign_start_configuration.gd").new()
 var runtime:=FixtureRuntime.new()
 flow.add_child(runtime)
 flow._singleplayer_runtime=runtime
 var scene:=Node.new()
 flow.add_child(scene)
 flow._active_mission=scene
 flow._active_autosave_next_msec=42
 flow._handle_active_restore_commit_failure(scene,{"ok":false,"reason":"test_interruption","publication_may_have_occurred":true})
 _check(flow._campaign_restore_interrupted and flow._campaign_start.active_restore_in_progress and flow._active_autosave_next_msec==0,"postcommit outcome freezes flow and keeps restore/save guard")
 var elapsed:float=flow._singleplayer_services_elapsed
 flow._process(10.0)
 _check(flow._singleplayer_services_elapsed==elapsed,"interrupted flow does not advance timers or automatic saves")
 var manual:Dictionary=flow.request_campaign_save()
 _check(manual.get("reason","")=="active_restore_pending","manual save rejected before any capture or write")
 var home_guard:Dictionary=flow._campaign_start.get_home_checkpoint_guard(flow,runtime)
 _check(home_guard.get("reason","")=="active_restore_pending","home save guard stays closed")
 for i in 180:
  if current_scene!=null and current_scene.scene_file_path=="res://scenes/ui/main_menu.tscn": break
  await process_frame
 var menu_ok:=current_scene!=null and current_scene.scene_file_path=="res://scenes/ui/main_menu.tscn"
 _check(menu_ok,"controlled menu transition succeeds")
 if menu_ok:
  var status:Label=current_scene.get("_status_label")
  var message:String=status.text if status!=null else ""
  _check(message.to_lower().contains("unterbrochen") and not message.to_lower().contains("ungültig"),"menu describes interruption rather than invalid save")
 _check(before_home==FileAccess.get_sha256(HOME.DEFAULT_PATH) and before_active==FileAccess.get_sha256(ACTIVE.DEFAULT_PATH),"existing checkpoint bytes unchanged")
 print("POSTCOMMIT_FLOW_FIXTURE checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)

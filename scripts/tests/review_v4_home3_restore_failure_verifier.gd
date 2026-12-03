extends SceneTree
## Controlled lock on a disposable copy of a real Home3 save. The flow's
## failure transition is observed rather than changing the test's scene.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
class FailingFlow extends "res://scripts/meta/meta_layer_flow.gd":
 var failure_calls:=0
 var penalty_calls:=0
 var lock_created:=false
 func _ensure_singleplayer_release_start_bootstrap()->void:
  super._ensure_singleplayer_release_start_bootstrap()
  if _campaign_start!=null and not Dictionary(_campaign_start.get("_v4_home_systems_candidate")).is_empty():
   lock_created=DirAccess.make_dir_absolute(ATOMIC.lock_path_for(SLOT.HOME_PATH))==OK
 func _apply_pending_total_loss_penalty()->bool:
  penalty_calls+=1
  return super._apply_pending_total_loss_penalty()
 func _campaign_load_failed(_interrupted_after_publication:bool=false)->void:
  failure_calls+=1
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
 var flow:Node=FLOW.instantiate()
 flow.set_script(FailingFlow)
 root.add_child(flow)
 for i in 4:await process_frame
 check(flow.get("lock_created")==true,"fixture introduces actual Atomic write lock after Home load")
 check(String(flow.get("_campaign_start").get("error_message")).contains("checkpoint_write_locked"),"real Home3 runtime restore reports lock failure")
 check(flow.get("failure_calls")==1,"flow schedules exactly one failure transition")
 check(flow.get("penalty_calls")==0,"failed restore does not apply loss penalty")
 var after:Array=[]
 for path in paths:after.append(FileAccess.get_sha256(path))
 check(before==after,"Home, Active, Loss and Introduction bytes remain unchanged")
 flow.queue_free();await process_frame
 print("V4_HOME3_RESTORE_FAILURE %d/%d"%[passed,failed]);quit(1 if failed else 0)

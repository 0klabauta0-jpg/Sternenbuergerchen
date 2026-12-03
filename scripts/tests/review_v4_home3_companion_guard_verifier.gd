extends SceneTree
## Controlled companion fixtures in a disposable copy of a real Home3 save.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const VIEW=preload("res://scripts/meta/campaign_save_projection.gd")
var passed:=0
var failed:=0
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 if FileAccess.file_exists(SLOT.ACTIVE_PATH) or FileAccess.file_exists(SLOT.LOSS_PATH):quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var intro:=FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:RefCounted=flow.get("_campaign_start")
 if not is_instance_valid(runtime) or not String(start.get("error_message")).is_empty():quit(2);return
 var active:Dictionary=SLOT.save_active_from_live(flow,runtime,String(start.get("_v4_home_version")),"missing")
 check(active.get("reason","")=="home3_active_unsupported" and not FileAccess.file_exists(SLOT.ACTIVE_PATH),"Home3 refuses unsupported Active save without writing")
 var loss:Dictionary=SLOT.stage_loss(flow,runtime,{},String(start.get("_v4_home_version")))
 check(loss.get("reason","")=="home3_pending_loss_unsupported" and not FileAccess.file_exists(SLOT.LOSS_PATH),"Home3 refuses unsupported Loss stage without writing")
 for path in [SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]:
  var f:=FileAccess.open(path,FileAccess.WRITE)
  if f==null:quit(2);return
  f.store_string("foreign isolated fixture");f.close()
  var fixture_hash:=FileAccess.get_sha256(path)
  var loaded:Dictionary=SLOT.load_candidate()
  var projected:Dictionary=VIEW.inspect_v4_saved().projection
  check(not loaded.get("ok",false) and not projected.get("continue_available",true),"foreign "+path.get_file()+" blocks load and overview")
  check(FileAccess.get_sha256(path)==fixture_hash and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"blocked companion and home bytes are unchanged")
  if DirAccess.remove_absolute(ProjectSettings.globalize_path(path))!=OK:quit(2);return
 check(FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash and FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")==intro,"Home and Introduction remain unchanged")
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame
 print("V4_HOME3_COMPANION_GUARD %d/%d"%[passed,failed]);quit(1 if failed else 0)

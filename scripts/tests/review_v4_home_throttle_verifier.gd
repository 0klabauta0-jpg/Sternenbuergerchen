extends SceneTree
## Actual V4 flow and save scope, disposable physically returned home only.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void: call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 var hashes:Array=[]
 for p in OLD:hashes.append(FileAccess.get_sha256(p))
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);flow.set_process(false);current_scene=flow;await process_frame
 var config:Variant=flow.get("_campaign_start");var runtime:Node=flow.get("_singleplayer_runtime")
 if not is_instance_valid(runtime) or config==null or not String(config.get("error_message")).is_empty():quit(2);return
 var first:Dictionary=config.save_home_checkpoint(flow,runtime,true)
 check(first.get("ok",false) and not first.get("throttled",false),"explicit actual home save is immediate")
 var second:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not second.get("ok",false) and second.get("deferred",false) and second.get("throttled",false),"automatic immediate repeat is throttled")
 var started:=Time.get_ticks_usec()
 var deferred_count:=0
 for n in 60:
  var sample:Dictionary=config.save_home_checkpoint(flow,runtime,false)
  if sample.get("deferred",false):deferred_count+=1
 print("V4_DEFERRED_60_CALLS count=%d elapsed_usec=%d"%[deferred_count,Time.get_ticks_usec()-started])
 check(deferred_count==60,"sixty repeated frame calls defer without a save")
 var source:=FileAccess.get_file_as_string("res://scripts/meta/campaign_start_configuration.gd")
 var from:=source.find("if not companion and _hex_save_throttled")
 var to:=source.find("if not force and scope == _hex_failed_scope",from)
 var deferred_branch:=source.substr(from,to-from) if from>=0 and to>from else ""
 var direct_content_reads:=deferred_branch.count("file_version(")+deferred_branch.count("get_sha256(")+deferred_branch.count("get_file_as_")+deferred_branch.count("save_from_live(")
 print("V4_DEFERRED_DIRECT_CONTENT_READS ",direct_content_reads)
 check(not deferred_branch.is_empty() and direct_content_reads==0,"deferral branch has no content hash, read, or save call")
 flow.set_process(true);for n in 3:await process_frame
 var frame:Dictionary=flow.get_meta("campaign_checkpoint_result",{})
 check(not frame.get("ok",false) and frame.get("deferred",false) and frame.get("throttled",false),"real flow process uses throttled result")
 flow.set_process(false)
 var presenter:Variant=flow.get("_campaign_tutorial")
 if is_instance_valid(presenter):
  flow.set_meta("campaign_checkpoint_result",{"ok":false,"reason":"checkpoint_changed"})
  presenter.refresh()
  check(String(presenter.get("_checkpoint_label").text).contains("fehlgeschlagen"),"presenter shows actual save failure")
  flow.set_meta("campaign_checkpoint_result",{"ok":false,"reason":"checkpoint_deferred","deferred":true})
  presenter.refresh()
  check(String(presenter.get("_checkpoint_label").text).contains("ausstehend"),"presenter refreshes failure to deferred")
  flow.set_meta("campaign_checkpoint_result",{"ok":false,"reason":"checkpoint_changed"})
  presenter.refresh()
  check(String(presenter.get("_checkpoint_label").text).contains("fehlgeschlagen"),"presenter refreshes deferred to failure")
 else:
  check(false,"campaign presenter exists for status transitions")
 var manual:Dictionary=config.save_home_checkpoint(flow,runtime,true)
 check(manual.get("ok",false) and not manual.get("throttled",false),"manual save bypasses throttle")
 var original_home:=FileAccess.get_file_as_bytes(SLOT.HOME_PATH)
 var changed:=FileAccess.open(SLOT.HOME_PATH,FileAccess.WRITE)
 changed.store_buffer(original_home);changed.store_string(" ");changed.close()
 var foreign_home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var deferred_home:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not deferred_home.get("ok",false) and deferred_home.get("deferred",false),"foreign HOME is not falsely confirmed during deferral")
 var foreign_home:Dictionary=config.save_home_checkpoint(flow,runtime,true)
 check(not foreign_home.get("ok",false) and FileAccess.get_sha256(SLOT.HOME_PATH)==foreign_home_hash,"explicit save rejects foreign HOME without modification")
 var still_failed:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not still_failed.get("ok",false) and not still_failed.get("deferred",false) and still_failed.get("retry_pending",false) and still_failed.get("reason","")=="checkpoint_changed","automatic follow-up preserves known HOME failure")
 if is_instance_valid(presenter):
  flow.set_meta("campaign_checkpoint_result",still_failed);presenter.refresh()
  check(String(presenter.get("_checkpoint_label").text).contains("fehlgeschlagen"),"presenter keeps known HOME error during backoff")
 var restore:=FileAccess.open(SLOT.HOME_PATH,FileAccess.WRITE);restore.store_buffer(original_home);restore.close()
 var rearmed:Dictionary=config.save_home_checkpoint(flow,runtime,true)
 check(rearmed.get("ok",false),"real HOME restored for independent missing-file case")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT.HOME_PATH))
 var missing:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not missing.get("ok",false) and not FileAccess.file_exists(SLOT.HOME_PATH),"missing HOME is rejected without recreation")
 restore=FileAccess.open(SLOT.HOME_PATH,FileAccess.WRITE);restore.store_buffer(original_home);restore.close()
 rearmed=config.save_home_checkpoint(flow,runtime,true)
 check(rearmed.get("ok",false),"real HOME restored after missing-file case")
 config.set("_v4_active_version","sha256:"+"a".repeat(64))
 var missing_active:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not missing_active.get("ok",false) and not missing_active.get("deferred",false),"missing expected ACTIVE is not deferred or accepted")
 config.set("_v4_active_version","missing")
 rearmed=config.save_home_checkpoint(flow,runtime,true)
 config.set("_v4_pending_version","sha256:"+"b".repeat(64))
 var missing_loss:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not missing_loss.get("ok",false) and not missing_loss.get("deferred",false),"missing expected LOSS is not deferred or accepted")
 config.set("_v4_pending_version","missing")
 rearmed=config.save_home_checkpoint(flow,runtime,true)
 flow.set("_total_loss_penalty_unsaved",true)
 var unbound_penalty:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not unbound_penalty.get("ok",false) and not unbound_penalty.get("deferred",false),"unbound pending penalty cannot be deferred or accepted")
 flow.set("_total_loss_penalty_unsaved",false)
 rearmed=config.save_home_checkpoint(flow,runtime,true)
 check(rearmed.get("ok",false),"valid owner can save after negative cases")
 var competing:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
 check(competing.get("ok",false),"real competing checkpoint lease acquired")
 if competing.get("ok",false):
  var blocked:Dictionary=config.save_home_checkpoint(flow,runtime,false)
  check(not blocked.get("ok",false) and not blocked.get("throttled",false),"automatic save observes real competing lease")
  LOCK.release_guarded(competing.handle)
  var retry:Dictionary=config.save_home_checkpoint(flow,runtime,false)
  check(not retry.get("ok",false) and retry.get("retry_pending",false),"automatic retry backs off after a failed attempt")
  var forced:Dictionary=config.save_home_checkpoint(flow,runtime,true)
  check(forced.get("ok",false) and not forced.get("throttled",false),"manual retry bypasses backoff")
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var foreign:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE)
 foreign.store_string("foreign active fixture");foreign.close()
 var foreign_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 var conflicting:Dictionary=config.save_home_checkpoint(flow,runtime,false)
 check(not conflicting.get("ok",false) and not conflicting.get("throttled",false),"new foreign active file cannot be hidden by throttle")
 check(FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash and FileAccess.get_sha256(SLOT.ACTIVE_PATH)==foreign_hash,"conflicting files remain unchanged")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==hashes,"introduction unchanged")
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame;await process_frame
 print("V4_HOME_THROTTLE %d/%d"%[passed,failed]);quit(1 if failed else 0)
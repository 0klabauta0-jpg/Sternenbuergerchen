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
 check(second.get("ok",false) and second.get("throttled",false),"automatic immediate repeat is throttled")
 flow.set_process(true);for n in 3:await process_frame
 var frame:Dictionary=flow.get_meta("campaign_checkpoint_result",{})
 check(frame.get("ok",false) and frame.get("throttled",false),"real flow process uses throttled result")
 flow.set_process(false)
 var manual:Dictionary=config.save_home_checkpoint(flow,runtime,true)
 check(manual.get("ok",false) and not manual.get("throttled",false),"manual save bypasses throttle")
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
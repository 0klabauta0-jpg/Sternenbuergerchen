extends SceneTree
## A is paused after its real slot save releases the lease but before it
## adopts the returned version; B then loads, refuels and saves in a new
## process. The assignment below models that exact production instruction.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
var passed:=0
var failed:=0
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 var intro_paths:=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
 var intro_versions:=[]
 for path:String in intro_paths:intro_versions.append(ATOMIC.file_version(path))
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:RefCounted=flow.get("_campaign_start")
 if not is_instance_valid(runtime) or not String(start.get("error_message")).is_empty():quit(2);return
 var written_a:Dictionary=SLOT.save_from_live(flow,runtime,String(start.get("_v4_home_version")))
 var version_a:=ATOMIC.file_version(SLOT.HOME_PATH)
 check(written_a.get("ok",false) and version_a.begins_with("sha256:"),"writer A writes a version")
 if not written_a.get("ok",false):quit(1);return
 var output:Array=[]
 var child_code:=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v4_version_writer_b.gd"],output,true)
 var version_b:=ATOMIC.file_version(SLOT.HOME_PATH)
 check(child_code==0 and str(output).contains("WRITER_B_RESULT true"),"separate writer B loads, refuels and saves")
 check(not str(output).contains("ERROR:") and not str(output).contains("SCRIPT ERROR"),"writer B reports no script or resource errors")
 check(version_b.begins_with("sha256:") and version_b!=version_a,"writer B publishes different bytes")
 var adopted_version:=String(written_a.get("written_version",SLOT.file_version()))
 check(adopted_version==version_a,"writer A adopts its own committed version")
 start.set("_v4_home_version",adopted_version)
 var retry:Dictionary=start.save_home_checkpoint(flow,runtime,true)
 check(not retry.get("ok",false) and retry.get("reason","")=="checkpoint_changed","writer A rejects its stale returned version")
 check(ATOMIC.file_version(SLOT.HOME_PATH)==version_b,"writer B bytes remain unchanged")
 var current_intro:=[]
 for path:String in intro_paths:current_intro.append(ATOMIC.file_version(path))
 check(current_intro==intro_versions,"Introduction home, active and loss files remain unchanged")
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame
 print("V4_HOME_WRITER_INTERLEAVE %d/%d"%[passed,failed]);quit(1 if failed else 0)

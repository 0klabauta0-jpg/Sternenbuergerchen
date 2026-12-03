extends SceneTree
## Disposable profile only. Checks V4 presentation reads no Introduction slot.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const VIEW=preload("res://scripts/meta/campaign_save_projection.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 if FileAccess.file_exists(SLOT.ACTIVE_PATH) or FileAccess.file_exists(SLOT.LOSS_PATH):quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var paths:=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
 var old:Array=[]
 for p in paths:old.append(FileAccess.get_sha256(p))
 var expected:Dictionary=HOME.load_checkpoint_bound(SLOT.HOME_PATH)
 var visible:Dictionary=VIEW.inspect_v4_saved()
 check(expected.get("ok",false) and visible.get("home",{}).get("payload",{})==expected.get("payload",{}) and visible.projection.get("kind","")=="home","V4 overview reads the V4 home, not Introduction")
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();flow.set_process(false);root.add_child(flow);current_scene=flow;await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 if not is_instance_valid(runtime):quit(2);return
 # Controlled projection-only failure cases; no actor or save is changed.
 var start=flow.get("_campaign_start")
 var expected_active:String=start.get("_v4_active_version")
 start.set("_v4_active_version","sha256:"+"b".repeat(64))
 var active_view:Dictionary=start.get_save_projection(flow,runtime)
 check(not active_view.get("can_save",true) and active_view.get("save_blocked_reason","")=="active_checkpoint_changed","missing expected Active cannot be displayed as safely saved")
 start.set("_v4_active_version",expected_active)
 var expected_pending:String=start.get("_v4_pending_version")
 start.set("_v4_pending_version","sha256:"+"a".repeat(64))
 var pending_view:Dictionary=start.get_save_projection(flow,runtime)
 check(not pending_view.get("can_save",true) and pending_view.get("save_blocked_reason","")=="pending_changed","missing expected Loss cannot be displayed as safely saved")
 start.set("_v4_pending_version",expected_pending)
 var old_penalty:Variant=flow.get("_total_loss_penalty_unsaved")
 flow.set("_total_loss_penalty_unsaved",true)
 pending_view=start.get_save_projection(flow,runtime)
 check(not pending_view.get("can_save",true) and pending_view.get("save_blocked_reason","")=="pending_changed","unsaved loss penalty without its file cannot be displayed as safely saved")
 flow.set("_total_loss_penalty_unsaved",old_penalty)
 check(not VIEW._matches_retired_digest("","") and not VIEW._matches_retired_digest("","a".repeat(64)),"empty or unreadable digest never retires Active")
 check(VIEW._matches_retired_digest("a".repeat(64),"a".repeat(64)) and not VIEW._matches_retired_digest("a".repeat(64),"b".repeat(64)),"only matching full digests retire Active")
 var file:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_string("invalid-active-fixture");file.close()
 var active_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 visible=VIEW.inspect_v4_saved()
 check(not visible.projection.get("continue_available",true) and visible.projection.get("kind","")=="none","invalid Active cannot be shown as a safe V4 Home")
 var live:Dictionary=flow.get("_campaign_start").get_save_projection(flow,runtime)
 check(not live.get("can_save",true) and live.get("save_blocked_reason","")=="active_checkpoint_changed","actual V4 exit projection does not promise a Home save over foreign Active")
 check(FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_hash and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"inspection does not rewrite Active or Home")
 file=FileAccess.open(SLOT.LOSS_PATH,FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_string("pending-loss-fixture");file.close()
 visible=VIEW.inspect_v4_saved()
 check(not visible.projection.get("continue_available",true) and visible.projection.get("blocked_reason","")=="pending_total_loss_unapplied","pending loss is conservatively blocked")
 live=flow.get("_campaign_start").get_save_projection(flow,runtime)
 check(not live.get("can_save",true) and live.get("save_blocked_reason","")=="pending_changed","actual V4 exit projection does not promise save over foreign pending loss")
 var after:Array=[]
 for p in paths:after.append(FileAccess.get_sha256(p))
 check(after==old,"Introduction bytes unchanged")
 flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame
 print("V4_PROJECTION_SCOPE %d/%d"%[passed,failed]);quit(1 if failed else 0)

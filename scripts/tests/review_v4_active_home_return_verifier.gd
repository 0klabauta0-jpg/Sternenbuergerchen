extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## Real V4 active save, actual objectives and homeward flight; isolated copy only.
const HOME_GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const V4_SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD_V4_HOME=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
func _run()->void:
 if not HOME_GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 var active_hash:=FileAccess.get_sha256(V4_SLOT.ACTIVE_PATH)
 var home_hash:=FileAccess.get_sha256(V4_SLOT.HOME_PATH)
 var old:Array=[]
 for p in OLD_V4_HOME:old.append(FileAccess.get_sha256(p))
 if not _check(START.request_v4_solo_experimental(self,"continue").get("ok",false),"V4 real active continue requested"):await _finish();return
 _flow=FLOW.instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 if not await _wait(func():return not is_instance_valid(_flow) or bool(_flow.get_meta("campaign_active_restore_complete",false)) or _flow.has_meta("campaign_active_restore_error"),90000,"V4 real active restoration reaches decision"):await _finish();return
 if not _check(is_instance_valid(_flow) and bool(_flow.get_meta("campaign_active_restore_complete",false)),"V4 real active mission restored"):await _finish();return
 var mission:Node=_flow.get("_active_mission")
 var identity:Dictionary=_flow.get("_active_singleplayer_identity")
 _craft_id=String(identity.get("craft_id",""));_pilot_id="campaign_pilot";_team_id="ft1";_crew_ids.assign(["campaign_leader"])
 var controller:Node=mission.get_node("TacticalController")
 controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 if not await _move_and_use(mission,"satellite_data","secure_satellite","res://maps/satellite_crash_site.json"):await _finish();return
 if not await _move_and_use(mission,"ship_return","return_to_ship","res://maps/satellite_crash_site.json"):await _finish();return
 if not await _wait(func():return String(Dictionary(_campaign().get("jobs",{})).get("satellite_recovery",{}).get("status","")) in ["pending_upload","completed"],90000,"V4 restored mission reaches verified return"):await _finish();return
 if not await _return_home_after_continue():await _finish();return
 if not await _wait(func():return _flow.get("_active_mission")==null,30000,"V4 mission instance released after physical home return"):await _finish();return
 _flow.call("_show_homebase")
 var saved:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 _check(saved.get("ok",false),"home save retires the real active artifact (%s)"%String(saved.get("reason","")))
 if saved.get("ok",false):
  var archive:=V4_SLOT.ACTIVE_PATH.trim_suffix(".json")+".retired-"+active_hash+".json"
  _check(FileAccess.file_exists(archive) and FileAccess.get_sha256(archive)==active_hash and not FileAccess.file_exists(V4_SLOT.ACTIVE_PATH),"old active artifact archived byte-for-byte")
  _check(FileAccess.get_sha256(V4_SLOT.HOME_PATH)!=home_hash,"new actual home state persisted")
 var after:Array=[]
 for p in OLD_V4_HOME:after.append(FileAccess.get_sha256(p))
 _check(after==old,"introduction files remain byte-identical")
 await _finish()
func _finish()->void:
 if is_instance_valid(_flow):_flow.process_mode=Node.PROCESS_MODE_DISABLED;_flow.queue_free()
 await process_frame;await process_frame
 print("V4_ACTIVE_HOME_RETURN passed=%d failed=%d"%[_passed,_failed])
 quit(1 if _failed else 0)

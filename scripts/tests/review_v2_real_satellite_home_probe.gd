extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## Real V2 active saved by review_h2_active_continue_verifier (71/0).
## No forced clock, actor, progress, damage or outcome.
const HOME_GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const LEGACY_HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LEGACY_ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
func _run()->void:
 if not HOME_GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V2_REAL_COPY")!="1":quit(2);return
 var active_hash:=FileAccess.get_sha256(LEGACY_ACTIVE.DEFAULT_PATH)
 if not _check(not active_hash.is_empty(),"real V2 active file exists"):await _finish();return
 if not _check(START.request_start(self,"campaign","continue").get("ok",false),"real V2 active continue requested"):await _finish();return
 _flow=FLOW.instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 if not await _wait(func():return not is_instance_valid(_flow) or bool(_flow.get_meta("campaign_active_restore_complete",false)) or _flow.has_meta("campaign_active_restore_error"),90000,"V2 actual active restoration reaches decision"):await _finish();return
 if not _check(is_instance_valid(_flow) and bool(_flow.get_meta("campaign_active_restore_complete",false)),"actual V2 mission restored"):await _finish();return
 var mission:Node=_flow.get("_active_mission");var identity:Dictionary=_flow.get("_active_singleplayer_identity")
 _craft_id=String(identity.get("craft_id",""));_pilot_id="campaign_pilot";_team_id="ft1";_crew_ids.assign(["campaign_leader"])
 var controller:Node=mission.get_node("TacticalController");controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 if not await _move_and_use(mission,"satellite_data","secure_satellite","res://maps/satellite_crash_site.json"):await _finish();return
 if not await _move_and_use(mission,"ship_return","return_to_ship","res://maps/satellite_crash_site.json"):await _finish();return
 if not await _wait(func():return String(Dictionary(_campaign().get("jobs",{})).get("satellite_recovery",{}).get("status","")) in ["pending_upload","completed"],90000,"real V2 mission reaches verified return"):await _finish();return
 if not await _return_home_after_continue():await _finish();return
 if not await _wait(func():return _flow.get("_active_mission")==null,30000,"V2 mission released after physical home return"):await _finish();return
 _flow.call("_show_homebase")
 var saved:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 _check(saved.get("ok",false),"actual V2 home saved (%s)"%String(saved.get("reason","ok")))
 var loaded:Dictionary=LEGACY_HOME.load_checkpoint()
 _check(loaded.get("ok",false) and String(loaded.get("payload",{}).get("campaign",{}).get("jobs",{}).get("satellite_recovery",{}).get("status",""))=="pending_upload","real recovered chip awaits Polisar in V2 home")
 await _finish()
func _finish()->void:
 if is_instance_valid(_flow):_flow.process_mode=Node.PROCESS_MODE_DISABLED;_flow.queue_free()
 await process_frame;await process_frame
 print("V2_REAL_SATELLITE_HOME passed=%d failed=%d"%[_passed,_failed]);quit(1 if _failed else 0)
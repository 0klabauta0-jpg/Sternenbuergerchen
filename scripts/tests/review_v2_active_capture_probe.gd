extends "res://scripts/tests/campaign_legacy_satellite_boarding_verifier.gd"
## Real V2 control path, bounded at Active capture in an isolated profile.
const ISOLATED=preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _configure_entry()->void:
 if not ISOLATED.verdict_from_environment().get("ok",false):
  printerr("isolated user profile required")
  quit(2)
  return
 super._configure_entry()
func _launch_and_land(scenario_id:String,map_path:String)->bool:
 if not await super._launch_and_land(scenario_id,map_path):return false
 var capture=load("res://scripts/mission/campaign_active_mission_capture.gd")
 var snapshot:Dictionary=capture.capture_components(_flow,_runtime)
 var deadline:=Time.get_ticks_msec()+30000
 while not snapshot.get("ok",false) and Time.get_ticks_msec()<deadline and String(snapshot.get("reason","")) in ["checkpoint_pending_work","checkpoint_clock_unsynced","checkpoint_pending_setup","mission_lifecycle_busy","mission_movement_pending","transport_transition_pending"]:
  await create_timer(0.1).timeout
  snapshot=capture.capture_components(_flow,_runtime)
 _check(snapshot.get("ok",false),"V2 real deployed mission is captured from V2 home (%s)"%String(snapshot.get("reason","")))
 if snapshot.get("ok",false):
  var wire:Variant=JSON.parse_string(JSON.stringify(snapshot.components,"",true,true))
  var preflight=load("res://scripts/mission/campaign_active_restore_preflight.gd")
  var candidate:Dictionary=preflight.prepare(wire,_runtime)
  _check(candidate.get("ok",false),"V2 detached world preflight accepts bound capture (%s)"%String(candidate.get("reason","")))
  if candidate.get("ok",false):candidate.root.free()
 return false # This probe ends after capture, before the independent boarding test.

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
  var domain=load("res://scripts/mission/campaign_active_checkpoint_validation.gd")
  var live:Dictionary=domain.validate_live({"schema":"campaign_active_checkpoint.v1","components":wire},_flow,_runtime)
  _check(live.get("ok",false),"V2 live world and scene validate together (%s)"%String(live.get("reason","")))
  var preflight=load("res://scripts/mission/campaign_active_restore_preflight.gd")
  var candidate:Dictionary=preflight.prepare(wire,_runtime)
  _check(candidate.get("ok",false),"V2 detached world preflight accepts bound capture (%s)"%String(candidate.get("reason","")))
  if candidate.get("ok",false):candidate.root.free()
  var factory=load("res://scripts/mission/campaign_active_scene_preflight.gd")
  var home:Dictionary=STORE.load_checkpoint()
  var created:Dictionary=factory.instantiate_scene(wire,home.get("payload",{}))
  _check(created.get("ok",false),"V2 fresh mission scene instantiates")
  if created.get("ok",false):
   var staged:Node=created.scene;staged.hide();staged.get_node("SimulationRoot").process_mode=Node.PROCESS_MODE_ALWAYS;staged.get_node("CombatLoopDriver").process_mode=Node.PROCESS_MODE_ALWAYS
   root.add_child(staged)
   for i in range(5):await physics_frame
   staged.get_node("SimulationRoot").process_mode=Node.PROCESS_MODE_DISABLED;staged.get_node("CombatLoopDriver").process_mode=Node.PROCESS_MODE_DISABLED
   var scene_candidate:Dictionary=factory.prepare(staged,wire,_runtime)
   _check(scene_candidate.get("ok",false),"V2 fresh mission scene preflight accepts capture (%s)"%String(scene_candidate.get("reason","")))
   if scene_candidate.get("ok",false):_check(factory.validate(scene_candidate).get("ok",false),"V2 scene candidate remains bound")
   var transaction=load("res://scripts/mission/campaign_active_world_transaction.gd")
   var joined:Dictionary=transaction.prepare(wire,_runtime,staged)
   _check(joined.get("ok",false),"V2 world and scene prepare together (%s)"%String(joined.get("reason","")))
   if joined.get("ok",false):_check(transaction.validate(joined).get("ok",false),"V2 joined candidates validate together")
   staged.queue_free();await process_frame
 return false # This probe ends after capture, before the independent boarding test.

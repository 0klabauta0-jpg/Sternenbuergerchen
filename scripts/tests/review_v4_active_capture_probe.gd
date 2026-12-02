extends "res://scripts/tests/review_v4_real_route_probe.gd"
## Real V4 flight and landing; capture only after natural owner quiescence.
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD_ACTIVE_PROBE=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var intro_hashes:Array=[]
func _configure_entry()->void:
 super._configure_entry()
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OLD_ACTIVE_PROBE[0]).get_base_dir())
 for index in range(OLD_ACTIVE_PROBE.size()):
  var old:=FileAccess.open(OLD_ACTIVE_PROBE[index],FileAccess.WRITE);old.store_string("isolated-old-sentinel-"+str(index));old.close()
  intro_hashes.append(FileAccess.get_sha256(OLD_ACTIVE_PROBE[index]))
func _launch_and_land(scenario_id:String,map_path:String)->bool:
 if not await super._launch_and_land(scenario_id,map_path):return false
 var capture=load("res://scripts/mission/campaign_active_mission_capture.gd")
 var snapshot:Dictionary=capture.capture_components(_flow,_runtime)
 var deadline:=Time.get_ticks_msec()+30000
 while not snapshot.get("ok",false) and Time.get_ticks_msec()<deadline and String(snapshot.get("reason","")) in ["checkpoint_pending_work","checkpoint_clock_unsynced","checkpoint_pending_setup","mission_lifecycle_busy","mission_movement_pending","transport_transition_pending"]:
  await create_timer(0.1).timeout
  snapshot=capture.capture_components(_flow,_runtime)
 _check(snapshot.get("ok",false),"V4 real deployed mission is captured from V4 home (%s)"%String(snapshot.get("reason","")))
 if snapshot.get("ok",false):
  var wire:Variant=JSON.parse_string(JSON.stringify(snapshot.components,"",true,true))
  var proof:=FileAccess.open("user://v4_active_capture_fixture.json",FileAccess.WRITE)
  proof.store_string(JSON.stringify(wire,"",true,true));proof.close()
  var domain=load("res://scripts/mission/campaign_active_checkpoint_validation.gd")
  var live:Dictionary=domain.validate_live({"schema":"campaign_active_checkpoint.v1","components":wire},_flow,_runtime)
  _check(live.get("ok",false),"V4 live world and scene validate together (%s)"%String(live.get("reason","")))
  var preflight=load("res://scripts/mission/campaign_active_restore_preflight.gd")
  var candidate:Dictionary=preflight.prepare(wire,_runtime)
  _check(candidate.get("ok",false),"V4 detached world preflight accepts bound capture (%s)"%String(candidate.get("reason","")))
  if candidate.get("ok",false):candidate.root.free()
  var forged:Dictionary=wire.duplicate(true);forged.home_sha256="0".repeat(64)
  _check(not preflight.prepare(forged,_runtime).get("ok",false),"V4 preflight rejects a foreign home hash")
  forged=wire.duplicate(true);forged.fleet.system_fingerprint="0".repeat(64)
  _check(not preflight.prepare(forged,_runtime).get("ok",false),"V4 preflight rejects a foreign fleet fingerprint")
  var factory=load("res://scripts/mission/campaign_active_scene_preflight.gd")
  var home:Dictionary=SLOT.load_candidate()
  var created:Dictionary=factory.instantiate_scene(wire,home.get("candidate",{}).get("payload",{}))
  _check(created.get("ok",false),"V4 fresh mission scene instantiates")
  if created.get("ok",false):
   var staged:Node=created.scene;staged.hide();staged.get_node("SimulationRoot").process_mode=Node.PROCESS_MODE_ALWAYS;staged.get_node("CombatLoopDriver").process_mode=Node.PROCESS_MODE_ALWAYS
   root.add_child(staged)
   for i in range(5):await physics_frame
   staged.get_node("SimulationRoot").process_mode=Node.PROCESS_MODE_DISABLED;staged.get_node("CombatLoopDriver").process_mode=Node.PROCESS_MODE_DISABLED
   var scene_candidate:Dictionary=factory.prepare(staged,wire,_runtime)
   _check(scene_candidate.get("ok",false),"V4 fresh mission scene preflight accepts capture (%s)"%String(scene_candidate.get("reason","")))
   if scene_candidate.get("ok",false):_check(factory.validate(scene_candidate).get("ok",false),"V4 scene candidate remains bound")
   var transaction=load("res://scripts/mission/campaign_active_world_transaction.gd")
   var joined:Dictionary=transaction.prepare(wire,_runtime,staged)
   _check(joined.get("ok",false),"V4 world and scene prepare together (%s)"%String(joined.get("reason","")))
   if joined.get("ok",false):_check(transaction.validate(joined).get("ok",false),"V4 joined candidates validate together")
   staged.queue_free();await process_frame
 var config:Variant=_flow.get("_campaign_start")
 var active_save:Dictionary=SLOT.save_active_from_live(_flow,_runtime,String(config.get("_v4_home_version")),"missing")
 var save_deadline:=Time.get_ticks_msec()+30000
 while not active_save.get("ok",false) and not FileAccess.file_exists(SLOT.ACTIVE_PATH) and Time.get_ticks_msec()<save_deadline and String(active_save.get("reason","")) in ["checkpoint_pending_work","checkpoint_clock_unsynced","checkpoint_pending_setup","mission_lifecycle_busy","mission_movement_pending","transport_transition_pending"]:
  await create_timer(0.1).timeout
  active_save=SLOT.save_active_from_live(_flow,_runtime,String(config.get("_v4_home_version")),"missing")
 _check(active_save.get("ok",false),"V4 real mission commits guarded active file (%s)"%String(active_save.get("reason","")))
 if active_save.get("ok",false):
  var active_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
  var stale:Dictionary=SLOT.save_active_from_live(_flow,_runtime,String(config.get("_v4_home_version")),"missing")
  _check(not stale.get("ok",false) and FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_hash,"stale active write preserves real active file")
 var after:Array=[]
 for path in OLD_ACTIVE_PROBE:after.append(FileAccess.get_sha256(path))
 _check(after==intro_hashes,"V4 capture leaves all introduction files byte-identical")
 # The bounded capture probe ends here. Returning false tells the inherited
 # driver to finish without running its separate, unrelated boarding check.
 return false

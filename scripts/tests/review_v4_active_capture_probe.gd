extends "res://scripts/tests/review_v4_real_route_probe.gd"
## Real V4 flight and landing; capture only after natural owner quiescence.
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
 var after:Array=[]
 for path in OLD_ACTIVE_PROBE:after.append(FileAccess.get_sha256(path))
 _check(after==intro_hashes,"V4 capture leaves all introduction files byte-identical")
 # The bounded capture probe ends here. Returning false tells the inherited
 # driver to finish without running its separate, unrelated boarding check.
 return false

extends "res://scripts/tests/hex_runtime_selection_verifier.gd"
const DRIVER=preload("res://scripts/tests/mission_combat_loop_driver.gd")
const LIFECYCLE=preload("res://scripts/mission/stable_mission_lifecycle_checkpoint.gd")
class QuietDriver extends DRIVER:
 var observed_in_driver: Dictionary={}
 var lifecycle: RefCounted
 var simulation: Node
 func _ready()->void: set_process(false);set_physics_process(false)
 func _refresh_mission_interaction_door_runtime_overrides()->void:
  observed_in_driver=lifecycle.export_state(simulation,self)
 func _refresh_runtime_authority(_sim:Node)->bool: return false
var probe_owner:RefCounted
var probe_root:Node
var probe_driver:Node
var observed:Dictionary={}
var seen_tick:int=-1
var request_nested:=false
var after_nested:Dictionary={}
var retire_during_signal:=false
var root_processing_in_listener:=true
func _after_driver(tick:int)->void:
 seen_tick=tick
 root_processing_in_listener=probe_root.is_processing_tick
 if retire_during_signal: probe_root.queue_free()
 observed=probe_owner.export_state(probe_root,probe_driver)
 if request_nested:
  request_nested=false
  probe_root._physics_process(1.0/60.0)
  after_nested=probe_owner.export_state(probe_root,probe_driver)
func _run()->void:
 var rig:Dictionary=_selection_rig(PackedStringArray(["a"]))
 rig.sim.set_physics_process(false)
 rig.map.set_tactical_grid_rules("")
 rig.sim.configure_hex_ground_runtime(rig.map,rig.terrain)
 var driver=QuietDriver.new()
 rig.scene.add_child(driver)
 driver.simulation_root_path=driver.get_path_to(rig.sim)
 driver.friendly_team_id="blue"
 driver._current_tick=rig.sim.tick_counter
 driver._mission_started_at_msec=maxi(Time.get_ticks_msec(),1)
 probe_owner=LIFECYCLE.new()
 probe_root=rig.sim
 probe_driver=driver
 driver.lifecycle=probe_owner
 driver.simulation=probe_root
 rig.sim.tick_processed.connect(driver._on_tick_processed)
 rig.sim.tick_processed.connect(_after_driver)
 _check(probe_owner.export_state(probe_root,probe_driver).get("ok",false),"stable capture before root tick succeeds")
 rig.sim._physics_process(1.0/60.0)
 _check(seen_tick==rig.sim.tick_counter and seen_tick==driver._current_tick,"real root tick reaches the later listener with matching tick")
 _check(not driver.observed_in_driver.get("ok",false),"combat driver cannot capture mid-callback")
 _check(not root_processing_in_listener,"existing is_processing_tick semantics remain unchanged")
 _check(not observed.get("ok",false) and observed.get("reason","")=="mission_lifecycle_busy","later tick listener cannot capture a partial fanout")
 _check(probe_owner.export_state(probe_root,probe_driver).get("ok",false),"stable capture after root tick succeeds")
 request_nested=true
 rig.sim._physics_process(1.0/60.0)
 _check(not observed.get("ok",false) and not after_nested.get("ok",false),"nested root tick keeps outer signal fanout blocked")
 _check(probe_owner.export_state(probe_root,probe_driver).get("ok",false),"outer signal return releases the guard")
 retire_during_signal=true
 rig.sim._physics_process(1.0/60.0)
 _check(not observed.get("ok",false) and probe_root.is_checkpoint_tick_notification_busy(),"retiring root remains blocked after fanout")
 rig.scene.free()
 print("SIMULATION_TICK_CHECKPOINT_BOUNDARY passed=%d failed=%d" % [passed,failed])
 quit(1 if failed else 0)

extends "res://scripts/tests/hex_runtime_selection_verifier.gd"
var signal_count := 0
func on_vital(_v) -> void:
 signal_count += 1
func _run() -> void:
 var script = load("res://scripts/mission/mission_actor_checkpoint_batch.gd")
 if script == null:
  _check(false,"actor batch owner exists")
  done()
  return
 var rig: Dictionary = _selection_rig(PackedStringArray(["a","b"]))
 var batch = script.new()
 var a = rig.actors.a
 var b = rig.actors.b
 a._set_vital_status("down",0,5)
 b._set_vital_status("down",0,8)
 var saved: Dictionary = JSON.parse_string(JSON.stringify(batch.export_actors(rig.sim)))
 _check(saved.get("ok", false),"actual registered actors export")
 a._set_vital_status("fit",a.max_health_points,0)
 b._set_vital_status("fit",b.max_health_points,0)
 var positions := {"a":a.global_position,"b":b.global_position}
 var prepared: Dictionary = batch.prepare_restore(rig.sim,saved,positions)
 _check(prepared.get("ok",false),"batch prepares")
 if prepared.get("ok",false):
  b._set_vital_status("down",0,1)
  _check(not batch.commit_restore(prepared.prepared).get("ok",false) and a.get_vital_state() == "fit", "stale second actor cannot publish the first")
  b._set_vital_status("fit",b.max_health_points,0)
  prepared = batch.prepare_restore(rig.sim,saved,positions)
  _check(prepared.get("ok",false),"fresh batch prepares")
  if prepared.get("ok",false):
   a.vital_status_changed.connect(on_vital)
   b.vital_status_changed.connect(on_vital)
   if not batch.has_method("_publish_restore") or not batch.has_method("finalize_restore"):
    _check(false, "batch supports separate model publication and notification")
   else:
    var checked: Dictionary = batch.validate_restore(prepared.prepared)
    batch._publish_restore(prepared.prepared, checked)
    _check(signal_count == 0, "no actor signals before all models publish")
    _check(a.get_vital_state()=="down" and b.get_vital_state()=="down" and a._vital_status.bleedout_ticks==5 and b._vital_status.bleedout_ticks==8,"both actual health states restored")
    _check(batch.finalize_restore(prepared.prepared).get("ok",false) and signal_count == 2, "notifications occur after publication")
 rig.scene.free()
 _test_queued_embarked_actor(script)
 _test_rebound_embarked_actor(script)
 _test_retiring_batch_owner(script)
 _test_retiring_batch_owner_before_prepare(script)
 done()
func done() -> void:
 print("RESULTS: %d passed, %d failed" % [passed,failed])
 if failed == 0: print("MISSION_ACTOR_BATCH_PASS")
 quit(0 if failed == 0 else 1)

func _test_queued_embarked_actor(script: GDScript) -> void:
 for queue_before_prepare in [true, false]:
  var rig: Dictionary = _selection_rig(PackedStringArray(["a", "b"]))
  var batch = script.new()
  var a = rig.actors.a
  var b = rig.actors.b
  var saved: Dictionary = JSON.parse_string(JSON.stringify(batch.export_actors(rig.sim)))
  var positions := {"a":a.global_position,"b":b.global_position}
  rig.units.unregister_unit("b")
  if queue_before_prepare: b.queue_free()
  var prepared: Dictionary = batch.prepare_restore(rig.sim,saved,positions,["b"])
  if queue_before_prepare:
   _check(not prepared.get("ok",false), "queued embarked actor cannot prepare")
  else:
   _check(prepared.get("ok",false), "live embarked actor prepares")
   b.queue_free()
   if prepared.get("ok",false):
    var before: Dictionary = a.export_mission_actor_checkpoint()
    var result: Dictionary = batch.commit_restore(prepared.prepared)
    _check(not result.get("ok",false) and a.export_mission_actor_checkpoint() == before, "queued embarked actor rejects batch without publishing crew")
  rig.scene.free()

func _test_rebound_embarked_actor(script: GDScript) -> void:
 var rig: Dictionary = _selection_rig(PackedStringArray(["a", "b"]))
 var batch = script.new()
 var a = rig.actors.a
 var b = rig.actors.b
 var saved: Dictionary = JSON.parse_string(JSON.stringify(batch.export_actors(rig.sim)))
 var positions := {"a":a.global_position,"b":b.global_position}
 rig.units.unregister_unit("b")
 var prepared: Dictionary = batch.prepare_restore(rig.sim,saved,positions,["b"])
 _check(prepared.get("ok",false), "known embarked actor prepares before replacement")
 if prepared.get("ok",false):
  var before: Dictionary = a.export_mission_actor_checkpoint()
  var replacement = b.duplicate()
  rig.scene.add_child(replacement)
  rig.sim.unregister_known_unit("b")
  _check(rig.sim.register_known_unit("b", replacement), "root accepts replacement after original binding is retired")
  var result: Dictionary = batch.commit_restore(prepared.prepared)
  _check(not result.get("ok",false) and a.export_mission_actor_checkpoint() == before, "rebound embarked identity rejects batch without publishing crew")
 rig.scene.free()

func _test_retiring_batch_owner(script: GDScript) -> void:
 for retire_registry in [true, false]:
  var rig: Dictionary = _selection_rig(PackedStringArray(["a"]))
  var batch = script.new()
  var a = rig.actors.a
  var saved: Dictionary = JSON.parse_string(JSON.stringify(batch.export_actors(rig.sim)))
  var positions := {"a":a.global_position}
  rig.units.unregister_unit("a")
  var prepared: Dictionary = batch.prepare_restore(rig.sim,saved,positions,["a"])
  _check(prepared.get("ok",false), "live root and registry prepare embarked actor")
  if prepared.get("ok",false):
   var before: Dictionary = a.export_mission_actor_checkpoint()
   if retire_registry: rig.units.queue_free()
   else: rig.sim.queue_free()
   var result: Dictionary = batch.commit_restore(prepared.prepared)
   _check(not result.get("ok",false) and a.export_mission_actor_checkpoint() == before, "retiring root or registry rejects embarked batch")
  rig.scene.free()

func _test_retiring_batch_owner_before_prepare(script: GDScript) -> void:
 for retire_registry in [true, false]:
  var rig: Dictionary = _selection_rig(PackedStringArray(["a"]))
  var batch = script.new()
  var a = rig.actors.a
  var saved: Dictionary = JSON.parse_string(JSON.stringify(batch.export_actors(rig.sim)))
  var positions := {"a":a.global_position}
  rig.units.unregister_unit("a")
  if retire_registry: rig.units.queue_free()
  else: rig.sim.queue_free()
  _check(not batch.export_actors(rig.sim,["a"]).get("ok",false), "retiring root or registry rejects capture")
  _check(not batch.prepare_restore(rig.sim,saved,positions,["a"]).get("ok",false), "retiring root or registry rejects preparation")
  rig.scene.free()

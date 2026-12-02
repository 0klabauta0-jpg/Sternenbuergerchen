extends "res://scripts/tests/hex_runtime_selection_verifier.gd"
## Direct actor-owner test; transport/ground prove boarding separately.
func _run() -> void:
	var batch = load("res://scripts/mission/mission_actor_checkpoint_batch.gd").new()
	var rig: Dictionary = _selection_rig(PackedStringArray(["a", "b"]))
	var a = rig.actors.a
	var b = rig.actors.b
	var saved: Dictionary = JSON.parse_string(JSON.stringify(batch.export_actors(rig.sim), "", true, true))
	var positions := {"a":a.global_position, "b":b.global_position}
	rig.units.unregister_unit("a")
	rig.units.unregister_unit("b")
	_check(not batch.prepare_restore(rig.sim, saved, positions).get("ok", true), "unregistered actors without explicit aboard binding rejected")
	var prepared: Dictionary = batch.prepare_restore(rig.sim, saved, positions, ["a", "b"])
	_check(prepared.get("ok", false), "two owner-bound staged actors prepare after exact JSON roundtrip")
	if prepared.get("ok", false):
		a._set_vital_status("down", 0, 5)
		_check(not batch.validate_restore(prepared.prepared).get("ok", true), "staged actor mutation invalidates candidate")
		a._set_vital_status("fit", a.max_health_points, 0)
	var altered: Dictionary = saved.duplicate(true)
	altered.actors.a["max_health"] = 1
	_check(not batch.prepare_restore(rig.sim, altered, positions, ["a", "b"]).get("ok", true), "forged staged actor rejected")
	rig.scene.free()
	print("REVIEW_INBOUND_STAGED_ACTORS passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

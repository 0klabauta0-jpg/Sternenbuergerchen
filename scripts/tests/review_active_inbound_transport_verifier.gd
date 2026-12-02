extends "res://scripts/tests/mca_r2c_dropship_cards_verifier.gd"
## Real owner contract with two crafted cards; end-to-end campaign is a separate verifier.
func _run() -> void:
	var fixture: Dictionary = _fixture()
	var controller: Node = fixture.controller
	var crew: Node = fixture.bindings.actors.crew
	crew.set_meta("dropship_embarked", true)
	controller.set("_deployed_unit_ids", {})
	controller.set("_deployed_unit_positions", {})
	controller.set("_embarked_unit_ids", {"crew":true,"pilot_0":true})
	controller.set("_drop_sequence_phase", "inbound")
	controller.set("_drop_sequence_unit_index", 0)
	controller.set("_drop_sequence_position", Vector2(-100.0,-50.0))
	controller.set("_drop_sequence_lz_position", Vector2(10.0,20.0))
	controller.set("_drop_sequence_timer", 0.0)
	controller.set("_drop_sequence_embarked_unit_ids", {"crew":true})
	var cards: Array = controller.get("_mission_drop_cards")
	cards[0]["state"] = "inbound"
	controller.set("_mission_drop_cards", cards)
	var before: Dictionary = controller.call("export_transport_checkpoint")
	_assert(before.has("value"), "fully boarded inbound has a transport checkpoint: %s" % before.get("reason", ""))
	if before.has("value"):
		var state1: Dictionary = controller.call("get_planning_state")
		var after: Dictionary = controller.call("export_transport_checkpoint")
		controller.call("get_planning_state")
		_assert(before == after and before == controller.call("export_transport_checkpoint"), "inbound export remains independent of HUD reads")
		_assert(String(_card(state1.mission_drop_cards, "craft").get("approach_angle", "")) == "NW" and String(state1.approach_angle) == "SE", "current and next approach angles remain distinct")
		var simulation: Node = fixture.bindings.simulation_root
		simulation.effects_queue.append({"effect_type":"dropship_deploy_unit"})
		_assert(not Dictionary(controller.call("export_transport_checkpoint")).has("value"), "open deploy effect blocks capture")
		simulation.effects_queue.clear()
		_assert(controller.call("export_transport_checkpoint") == before, "rejected pending effect leaves transport unchanged")
		var prepared: Dictionary = controller.call("prepare_transport_checkpoint_candidate", _wire(before), fixture.bindings)
		_assert(prepared.get("ok", false), "inbound candidate prepares")
		if prepared.get("ok", false):
			var malformed: Dictionary = prepared.candidate.duplicate()
			malformed["state"] = {}
			_assert(not controller.call("validate_transport_checkpoint_candidate", malformed, fixture.bindings).get("ok", true), "malformed candidate is rejected safely")
			controller.set("_drop_sequence_timer", 0.125)
			_assert(not controller.call("validate_transport_checkpoint_candidate", prepared.candidate, fixture.bindings).get("ok", true), "changed candidate is rejected")
			controller.set("_drop_sequence_timer", 0.0)
		for kind in ["phase", "index", "hex", "pilot", "foreign", "missing_embarked", "double_presence", "angle", "timer", "invalid_arrival", "v2_without_inbound", "legacy"]:
			var altered: Dictionary = Dictionary(CODEC.decode_value(before.value).value)
			var schema: String = before.schema
			match kind:
				"phase": altered.primary.phase = "unloading"
				"index": altered.primary.unit_index = 1
				"hex": altered.primary.hex_admission = {"open": true}
				"pilot": altered.fields._mission_drop_cards[0].pilot_unit_id = "foreign"
				"foreign": altered.primary.embarked_unit_ids["foreign"] = true
				"missing_embarked": altered.primary.embarked_unit_ids.erase("crew")
				"double_presence": altered.fields._deployed_unit_ids["crew"] = true
				"angle": altered.primary.approach_angle = "INVALID"
				"timer": altered.primary.timer = 1.0
				"invalid_arrival": altered.primary.arrival_mode = "hover"
				"v2_without_inbound":
					altered.primary.phase = "complete"
					altered.fields._mission_drop_cards[0].state = "complete"
				"legacy": schema = "mission_transport_checkpoint.v1"
			var forged := {"schema":schema, "value":CODEC.encode_value(altered).value}
			var rejected: Dictionary = controller.call("prepare_transport_checkpoint_candidate", _wire(forged), fixture.bindings)
			_assert(not rejected.get("ok", true) and controller.call("export_transport_checkpoint") == before, "invalid %s rejected without live mutation" % kind)
		var circle: Dictionary = Dictionary(CODEC.decode_value(before.value).value)
		circle.primary.arrival_mode = "circle"
		var valid_circle := {"schema":before.schema, "value":CODEC.encode_value(circle).value}
		_assert(controller.call("prepare_transport_checkpoint_candidate", _wire(valid_circle), fixture.bindings).get("ok", false), "bound inbound circle candidate prepares")
		circle.primary.embarked_unit_ids.erase("crew")
		var missing_circle := {"schema":before.schema, "value":CODEC.encode_value(circle).value}
		_assert(not controller.call("prepare_transport_checkpoint_candidate", _wire(missing_circle), fixture.bindings).get("ok", true), "circle cannot restore without boarded crew")
	for phase in ["landed", "unloading", "outbound"]:
		controller.set("_drop_sequence_phase", phase)
		_assert(not Dictionary(controller.call("export_transport_checkpoint")).has("value"), phase + " remains blocked")
	fixture.host.free()
	print("REVIEW_INBOUND_TRANSPORT passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

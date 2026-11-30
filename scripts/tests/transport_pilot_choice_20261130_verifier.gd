extends SceneTree
## Reviewfix S2, 30.11.2026: Die Entscheidung "Pilot steigt mit aus" je Schiff (_pilot_stays_aboard_by_craft) ist Teil des Transport-Checkpoints.
## Ebene des Besitzers (Controller-Fixture wie transport_checkpoint_verifier): Rundlauf, Standardwert, alter Stand ohne Feld, zwei unabhaengige Schiffe,
## Trennung von aktueller Position (embarked/deployed) und Entscheidung, Ablehnung kaputter Werte, zweiter Export.
## Schlusszeile: TRANSPORT_PILOT_CHOICE checks=N failures=M
const CONTROLLER = preload("res://scripts/tests/mission_tactical_sandbox_controller.gd")
const ROOT = preload("res://scripts/core/simulation_root.gd")
const ACTOR = preload("res://scripts/npc/test_unit.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const POLISA_CRAFT = preload("res://scripts/mission/polisa_station_craft_runtime.gd")
const FIELD := "_pilot_stays_aboard_by_craft"
var checks := 0
var failures := 0

func _initialize() -> void:
	_single_craft()
	_two_crafts()
	_malformed()
	print("TRANSPORT_PILOT_CHOICE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func _wire(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state))

func _field(state: Dictionary) -> Variant:
	if not state.has("value"): return null
	return CODEC.decode_value(state.value).value.fields.get(FIELD)

func _reload(rig: Dictionary, state: Dictionary) -> Dictionary:
	var bindings: Dictionary = bind(rig)
	var prepared: Dictionary = rig.controller.prepare_transport_checkpoint_candidate(_wire(state), bindings)
	if not prepared.ok: return prepared
	var validated: Dictionary = rig.controller.validate_transport_checkpoint_candidate(prepared.candidate, bindings)
	if not validated.ok: return validated
	rig.controller._publish_transport_checkpoint(prepared.candidate)
	return {"ok":true}

func _single_craft() -> void:
	var source: Dictionary = fixture()
	var target: Dictionary = fixture()
	# Standard: der Pilot bleibt an Bord, das Feld ist leer.
	var default_state: Dictionary = source.controller.export_transport_checkpoint()
	_check(default_state.has("value"), "Standardstand exportiert")
	_check(source.controller.call("_is_pilot_kept_aboard", "craft", "crew") and not source.controller.call("_is_pilot_disembark_selected", "craft"), "Standard: Pilot bleibt an Bord")
	# Entscheidung "steigt mit aus" ueber den echten Command-Pfad.
	var toggled: Dictionary = source.controller.request_campaign_pilot_disembark_toggle("craft")
	_check(bool(toggled.get("ok", false)) and bool(toggled.get("pilot_disembarks", false)), "Schalter: Pilot steigt aus")
	var state: Dictionary = source.controller.export_transport_checkpoint()
	_check(state.has("value"), "Stand mit Entscheidung exportiert")
	_check(_field(state) == {"craft":false}, "Entscheidung steht im Checkpointfeld (%s)" % str(_field(state)))
	var data: Dictionary = CODEC.decode_value(state.value).value
	_check(data.fields._embarked_unit_ids == {} and data.fields._deployed_unit_ids == {"crew":true}, "Position des Piloten bleibt eigenes Feld, unabhaengig von der Entscheidung")
	# Rundlauf in einen frischen Controller, der die Gegenentscheidung traegt.
	target.controller.set(FIELD, {"craft":true})
	var loaded := _reload(target, state)
	_check(loaded.ok, "Laden mit Entscheidung (%s)" % str(loaded))
	_check(target.controller.call("_is_pilot_disembark_selected", "craft") and not target.controller.call("_is_pilot_kept_aboard", "craft", "crew"), "nach dem Laden steigt der Pilot aus")
	_check(target.controller.export_transport_checkpoint() == state, "zweiter Export ist identisch zum ersten")
	# Zurueckschalten nach dem Laden und erneut exportieren.
	target.controller.request_campaign_pilot_disembark_toggle("craft")
	_check(target.controller.call("_is_pilot_kept_aboard", "craft", "crew") and _field(target.controller.export_transport_checkpoint()) == {"craft":true}, "Zurueckschalten wird wieder exportiert")
	# Alter Stand ohne Feld: laedt, Standard gilt, auch wenn der Zielcontroller vorher eine Entscheidung hielt.
	var old: Dictionary = CODEC.decode_value(state.value).value
	old.fields.erase(FIELD)
	var old_state := {"schema":state.schema, "value":CODEC.encode_value(old).value}
	source.controller.set(FIELD, {"craft":false})
	var old_loaded := _reload(source, old_state)
	_check(old_loaded.ok, "alter Stand ohne Feld laedt (%s)" % str(old_loaded))
	_check(Dictionary(source.controller.get(FIELD)).is_empty() and source.controller.call("_is_pilot_kept_aboard", "craft", "crew"), "alter Stand: Standard gilt (Pilot bleibt an Bord)")
	_check(_field(source.controller.export_transport_checkpoint()) == {}, "alter Stand: erneuter Export enthaelt das Feld mit Standardwert")
	source.host.free()
	target.host.free()

func _two_crafts() -> void:
	var rig: Dictionary = two_craft_rig()
	var controller: Node = rig.controller
	controller.request_campaign_pilot_disembark_toggle("craft")
	var state: Dictionary = controller.export_transport_checkpoint()
	_check(state.has("value"), "zwei Schiffe: Export")
	if not state.has("value"):
		print(state); rig.host.free(); return
	_check(_field(state) == {"craft":false}, "zwei Schiffe: nur Schiff 1 traegt die Entscheidung (%s)" % str(_field(state)))
	# Zielzustand mit umgekehrten Entscheidungen
	controller.set(FIELD, {"craft":true, "craft_b":false})
	var loaded := _reload(rig, state)
	_check(loaded.ok, "zwei Schiffe: Laden (%s)" % str(loaded))
	_check(controller.call("_is_pilot_disembark_selected", "craft") and not controller.call("_is_pilot_disembark_selected", "craft_b"), "zwei Schiffe: Schiff 1 steigt aus, Schiff 2 bleibt Standard")
	_check(controller.call("_is_pilot_kept_aboard", "craft_b", "pilot_b") and not controller.call("_is_pilot_kept_aboard", "craft", "crew"), "zwei Schiffe: Pilotenbindung je Schiff getrennt")
	controller.request_campaign_pilot_disembark_toggle("craft_b")
	controller.request_campaign_pilot_disembark_toggle("craft")
	var both: Dictionary = controller.export_transport_checkpoint()
	_check(_field(both) == {"craft":true, "craft_b":false}, "zwei Schiffe: unabhaengige Aenderung im Export (%s)" % str(_field(both)))
	var again := _reload(rig, both)
	_check(again.ok and controller.call("_is_pilot_disembark_selected", "craft_b") and not controller.call("_is_pilot_disembark_selected", "craft") and controller.export_transport_checkpoint() == both, "zwei Schiffe: zweiter Rundlauf (%s)" % str(again))
	rig.host.free()

func _malformed() -> void:
	var rig: Dictionary = fixture()
	rig.controller.request_campaign_pilot_disembark_toggle("craft")
	var state: Dictionary = rig.controller.export_transport_checkpoint()
	for kind in ["type", "foreign_craft", "value", "extra_field"]:
		var bad: Dictionary = CODEC.decode_value(state.value).value
		match kind:
			"type": bad.fields[FIELD] = [true]
			"foreign_craft": bad.fields[FIELD] = {"stranger":false}
			"value": bad.fields[FIELD] = {"craft":"no"}
			"extra_field": bad.fields["_unknown_field"] = 1
		var altered := {"schema":state.schema, "value":CODEC.encode_value(bad).value}
		var result: Dictionary = rig.controller.prepare_transport_checkpoint_candidate(altered, bind(rig))
		_check(not result.ok, "kaputte Entscheidung wird abgelehnt: " + kind)
	rig.host.free()

func fixture() -> Dictionary:
	var host := Node.new()
	host.set_meta("campaign_ground_pilot_id", "crew")
	host.set_meta("singleplayer_visit_identities", {"craft":{"craft_id":"craft","unit_ids":["crew"],"location_id":"satellite"}})
	var controller := CONTROLLER.new()
	controller.name = "TacticalController"
	host.add_child(controller)
	var simulation := ROOT.new()
	simulation.name = "SimulationRoot"
	host.add_child(simulation)
	var actor := ACTOR.new()
	actor.unit_id = "crew"
	actor.set_meta("dropship_embarked", false)
	host.add_child(actor)
	simulation._known_units_by_id["crew"] = actor
	controller.set("_mission_drop_cards", [{"craft_id":"craft","model_id":"cutlass","pilot_unit_id":"crew","state":"complete"}])
	controller.set("_mission_drop_craft_id", "craft")
	controller.set("_mission_drop_pilot_unit_id", "crew")
	controller.set("_deployed_unit_ids", {"crew":true})
	controller.set("_deployed_unit_positions", {"crew":Vector2.ZERO})
	controller.set("_drop_sequence_phase", "complete")
	controller.set("_drop_sequence_craft_id", "craft")
	controller.set("_drop_sequence_units", [actor])
	controller.set("_drop_sequence_unit_index", 1)
	controller.set("_live_drop_bootstrap_consumed", true)
	return {"host":host,"controller":controller,"simulation":simulation,"actor":actor,"actors":{"crew":actor},"identities":{"craft":{"model_id":"cutlass"}}}

# Zweites Schiff wie in transport_checkpoint_verifier::_multicraft (Pilot b geparkt an Bord).
func two_craft_rig() -> Dictionary:
	var rig: Dictionary = fixture()
	var controller: Node = rig.controller
	var actor := ACTOR.new()
	actor.unit_id = "pilot_b"
	actor.set_meta("dropship_embarked", true)
	rig.host.add_child(actor)
	rig.simulation._known_units_by_id["pilot_b"] = actor
	var visits: Dictionary = rig.host.get_meta("singleplayer_visit_identities")
	visits["craft_b"] = {"craft_id":"craft_b", "unit_ids":[], "location_id":"satellite"}
	rig.host.set_meta("singleplayer_visit_identities", visits)
	var cards: Array = controller.get("_mission_drop_cards")
	cards.append({"craft_id":"craft_b","model_id":"buccaneer","pilot_unit_id":"pilot_b","state":"complete"})
	var sequence: Dictionary = POLISA_CRAFT.parked_sequence({"craft_id":"craft_b","model_id":"buccaneer","craft_type":"fighter"}, {"position":Vector2(900,900),"pad_id":"pad_b"})
	sequence["units"] = [actor]
	sequence["embarked_unit_ids"] = {"pilot_b":true}
	sequence["progress"] = 100.0
	sequence["service_reentry"] = true
	controller.set("_parallel_drop_sequences_by_craft", {"craft_b":sequence})
	rig.actors["pilot_b"] = actor
	rig.identities["craft_b"] = {"model_id":"buccaneer"}
	return rig

func bind(f: Dictionary) -> Dictionary:
	return {"actors":f.actors,"simulation_root":f.simulation,"visits":f.host.get_meta("singleplayer_visit_identities"),"craft_identities":f.identities}

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
		print("FAIL: ", label)

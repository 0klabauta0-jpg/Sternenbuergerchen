extends SceneTree
## Missionscontroller-Aufteilung, Phase B (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_2026_11_30.md), Grenze G2:
## Pilotenwahl fuer die naechste Absetzung (Feld _pilot_stays_aboard_by_craft, Setzer request_campaign_pilot_disembark_toggle,
## Transport-Checkpointfeld). Echte Szene mission_reactivity_test.tscn. Die Wahl wird nur ueber oeffentliche Einstiege beobachtet:
## der Rueckgabewert des Schalters (pilot_disembarks) ist der Lesezugriff, export_/prepare_/validate_transport_checkpoint_* der
## Speicher-/Ladeweg (der Veroeffentlichungsschritt _publish_transport_checkpoint ist derselbe Einstieg wie in
## scripts/mission/campaign_active_scene_preflight.gd:160). Es werden keine privaten Controllerfelder gelesen oder gesetzt.
## Der Lauf ueber Menue-Speichern -> Continue -> echte Absetzung bleibt bei pilot_choice_continue_20261130_verifier (Referenzlauf).
## Schlusszeile: MCA_G2 passed=N failed=M

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== MCA_G2 Pilotenwahl je Schiff: Schalter, Speichern, Laden ===")
	var rig_a: Dictionary = await _new_rig()
	var a: Node = rig_a.controller
	# Standard: unbekanntes Schiff wird abgelehnt, die Wahl faengt beim Standard an (Pilot bleibt an Bord).
	var unknown: Dictionary = a.call("request_campaign_pilot_disembark_toggle", "nope")
	_assert(not bool(unknown.get("ok", true)) and String(unknown.get("reason", "")) == "craft_unavailable", "unbekanntes Schiff wird abgelehnt (%s)" % str(unknown))
	var blank: Dictionary = a.call("request_campaign_pilot_disembark_toggle", "  ")
	_assert(not bool(blank.get("ok", true)), "leere Schiffskennung wird abgelehnt")
	var first: Dictionary = a.call("request_campaign_pilot_disembark_toggle", "craft_a")
	_assert(bool(first.get("ok", false)) and bool(first.get("pilot_disembarks", false)), "Schiff A: erster Schalter = Pilot steigt mit aus")
	var back: Dictionary = a.call("request_campaign_pilot_disembark_toggle", "craft_a")
	_assert(bool(back.get("ok", false)) and not bool(back.get("pilot_disembarks", true)), "Schiff A: zweiter Schalter = zurueck auf Standard")
	_assert(bool(Dictionary(a.call("request_campaign_pilot_disembark_toggle", "craft_a")).get("pilot_disembarks", false)), "Schiff A: erneut = steigt mit aus")
	var b_first: Dictionary = a.call("request_campaign_pilot_disembark_toggle", "craft_b")
	_assert(bool(b_first.get("pilot_disembarks", false)), "Schiff B: eigene Wahl, vom Zustand A unabhaengig (startet beim Standard)")
	a.call("request_campaign_pilot_disembark_toggle", "craft_b")
	# Jetzt: A = steigt aus, B = Standard.

	# Planungszustand bleibt frei von der Wahl: sie gehoert nicht in get_planning_state (Besitz bleibt beim Transportstand).
	var planning: Dictionary = Dictionary(a.call("get_planning_state"))
	var leaked := false
	for key in planning.keys():
		if String(key).contains("pilot_stays") or String(key).contains("pilot_disembark"):
			leaked = true
	_assert(not leaked, "Planungszustand traegt die Pilotenwahl nicht")

	# Speichern: Transportstand exportieren.
	var exported: Dictionary = a.call("export_transport_checkpoint")
	_assert(exported.has("value"), "Export des Transportstands gelingt (%s)" % str(exported.get("reason", "")))
	if not exported.has("value"):
		await _end([rig_a])
		return
	var data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	var stored: Dictionary = Dictionary(Dictionary(data.get("fields", {})).get("_pilot_stays_aboard_by_craft", {}))
	# Wire-Vertrag: nur Schiffe mit Karte, bool-Werte; A steigt aus (false), B steht auf Standard und ist (noch) nicht eingetragen oder true.
	_assert(stored.get("craft_a", true) == false, "Wire: Schiff A traegt 'bleibt nicht an Bord' (%s)" % str(stored))
	_assert(not stored.has("craft_b") or stored.get("craft_b") == true, "Wire: Schiff B bleibt beim Standard (%s)" % str(stored))
	_assert(a.call("export_transport_checkpoint") == exported, "Wire: zweiter Export ist identisch")

	# Laden in eine frische Szene (Continue-Ersatz). Dort hat der Controller zuerst eine ABWEICHENDE Wahl (B steigt aus, A Standard).
	var rig_b: Dictionary = await _new_rig()
	var b: Node = rig_b.controller
	b.call("request_campaign_pilot_disembark_toggle", "craft_b")
	var wire: Dictionary = JSON.parse_string(JSON.stringify(exported))
	var prepared: Dictionary = b.call("prepare_transport_checkpoint_candidate", wire, rig_b.bindings)
	_assert(bool(prepared.get("ok", false)), "Laden: Vorbereiten (%s)" % str(prepared.get("reason", "")))
	if bool(prepared.get("ok", false)):
		var validated: Dictionary = b.call("validate_transport_checkpoint_candidate", prepared.candidate, rig_b.bindings)
		_assert(bool(validated.get("ok", false)), "Laden: Validieren (%s)" % str(validated.get("reason", "")))
		b.call("_publish_transport_checkpoint", prepared.candidate)
		# Beobachtung ueber den Schalter: er kehrt den geladenen Wert um.
		var a_after: Dictionary = b.call("request_campaign_pilot_disembark_toggle", "craft_a")
		_assert(not bool(a_after.get("pilot_disembarks", true)), "Laden: Schiff A kam mit 'steigt aus' an (Schalter kehrt auf Standard um)")
		b.call("request_campaign_pilot_disembark_toggle", "craft_a")
		var b_after: Dictionary = b.call("request_campaign_pilot_disembark_toggle", "craft_b")
		_assert(bool(b_after.get("pilot_disembarks", false)), "Laden: Schiff B kam auf Standard an, die Vorbelegung der Zielszene ist ersetzt")
		b.call("request_campaign_pilot_disembark_toggle", "craft_b")
		_assert(b.call("export_transport_checkpoint") == exported, "Laden: erneuter Export ist identisch zum gespeicherten Stand")

	# Alter Stand ohne Feld: laedt, Standard gilt, auch wenn die Zielszene vorher eine Wahl hielt.
	var old_data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	old_data.fields.erase("_pilot_stays_aboard_by_craft")
	var old_state := {"schema": exported.schema, "value": CODEC.encode_value(old_data).value}
	var rig_c: Dictionary = await _new_rig()
	var c: Node = rig_c.controller
	c.call("request_campaign_pilot_disembark_toggle", "craft_a")
	var old_prepared: Dictionary = c.call("prepare_transport_checkpoint_candidate", JSON.parse_string(JSON.stringify(old_state)), rig_c.bindings)
	_assert(bool(old_prepared.get("ok", false)), "Altstand ohne Feld: Vorbereiten (%s)" % str(old_prepared.get("reason", "")))
	if bool(old_prepared.get("ok", false)):
		c.call("_publish_transport_checkpoint", old_prepared.candidate)
		var old_a: Dictionary = c.call("request_campaign_pilot_disembark_toggle", "craft_a")
		_assert(bool(old_a.get("pilot_disembarks", false)), "Altstand: Standard gilt (der Schalter geht von 'bleibt an Bord' aus)")

	# Kaputte Wahl wird abgelehnt.
	for kind in ["type", "foreign_craft", "value"]:
		var bad_data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
		match kind:
			"type":
				bad_data.fields["_pilot_stays_aboard_by_craft"] = [true]
			"foreign_craft":
				bad_data.fields["_pilot_stays_aboard_by_craft"] = {"stranger": false}
			"value":
				bad_data.fields["_pilot_stays_aboard_by_craft"] = {"craft_a": "no"}
		var bad_state := {"schema": exported.schema, "value": CODEC.encode_value(bad_data).value}
		var rejected: Dictionary = a.call("prepare_transport_checkpoint_candidate", JSON.parse_string(JSON.stringify(bad_state)), rig_a.bindings)
		_assert(not bool(rejected.get("ok", true)), "kaputte Wahl wird abgelehnt: %s" % kind)

	await _end([rig_a, rig_b, rig_c])


func _end(rigs: Array) -> void:
	for rig in rigs:
		var mission: Node = rig.get("mission")
		if mission != null and is_instance_valid(mission):
			mission.queue_free()
	await process_frame
	print("MCA_G2 passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


## Echte Missionsszene mit zwei geparkten Schiffen ohne Besatzung (Karten ueber den oeffentlichen set_planning_state).
func _new_rig() -> Dictionary:
	var mission: Node = MISSION_SCENE.instantiate()
	mission.name = "Mission"
	root.add_child(mission)
	await process_frame
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	var state: Dictionary = Dictionary(controller.call("get_planning_state"))
	state["mission_drop_craft_id"] = "craft_a"
	state["mission_drop_state"] = "complete"
	state["has_lz_position"] = false
	state["embarked_unit_ids"] = []
	state["deployed_unit_ids"] = []
	state["selected_fireteams"] = []
	state["mission_drop_cards"] = [
		{"craft_id": "craft_a", "model_id": "cutlass", "display_name": "A", "state": "complete", "progress": 100.0, "passenger_count": 0, "embarked_unit_ids": [], "boarded_fireteam_ids": [], "has_lz_position": false, "approach_angle": "NW"},
		{"craft_id": "craft_b", "model_id": "buccaneer", "display_name": "B", "state": "complete", "progress": 100.0, "passenger_count": 0, "embarked_unit_ids": [], "boarded_fireteam_ids": [], "has_lz_position": false, "approach_angle": "NW"},
	]
	controller.call("set_planning_state", state)
	var visits: Dictionary = {}
	var identities: Dictionary = {"craft_a": {"model_id": "cutlass"}, "craft_b": {"model_id": "buccaneer"}}
	var bindings := {"actors": {}, "simulation_root": simulation, "visits": visits, "craft_identities": identities}
	return {"mission": mission, "controller": controller, "simulation": simulation, "bindings": bindings}


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		push_error("FAIL: %s" % message)
		print("FAIL: %s" % message)

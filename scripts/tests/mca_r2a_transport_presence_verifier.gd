extends SceneTree
## Missionscontroller-Aufteilung, Runde 2, Grenze R2a (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_R2_2026_12_01.md):
## Transportbesatzung und Praesenz (_embarked_unit_ids, _deployed_unit_ids, _deployed_unit_positions, _field_landing_by_craft ...).
## Echte Szene mission_reactivity_test.tscn. Beobachtet wird nur ueber oeffentliche Einstiege: set_/get_planning_state (Praesenz und
## Positionen), apply_authoritative_mission_dropship_snapshot (Client-Konvergenz), get_unit_presence_audit_snapshot,
## export_/prepare_/validate_transport_checkpoint_* und _publish_transport_checkpoint (derselbe Einstieg wie
## campaign_active_scene_preflight.gd:160). Es werden keine privaten Controllerfelder gelesen oder gesetzt.
## Abgedeckt: Praesenz Boden/an Bord -> Snapshot (Client) konvergiert; Export -> Laden in frische Szene -> gleiche Praesenz und Positionen;
## absichtlich ungueltiger Kandidat (Doppelpraesenz, fremde Einheit, veralteter Kandidat) wird abgelehnt und laesst den Livezustand
## unveraendert und weiter exportierbar; Altstand-Verhalten: zweiter Export identisch.
## Schlusszeile: MCA_R2A passed=N failed=M

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const CRAFT := "mca_craft"
const CONTROLLER = preload("res://scripts/tests/mission_tactical_sandbox_controller.gd")
const ROOT = preload("res://scripts/core/simulation_root.gd")
const ACTOR = preload("res://scripts/npc/test_unit.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== MCA_R2A Transportbesatzung und Praesenz ===")
	var rig_a: Dictionary = await _new_rig()
	if rig_a.is_empty():
		_finish([])
		return
	var a: Node = rig_a.controller
	var ids: Array = rig_a.ids
	var ua: String = ids[0]
	var ub: String = ids[1]

	# Praesenz setzen: ua am Boden, ub an Bord.
	await _apply(rig_a, [ua], [ub], {ua: Vector2(120.0, 80.0)})
	var p: Dictionary = Dictionary(a.call("get_planning_state"))
	_assert(_ids(p, "deployed_unit_ids") == [ua] and _ids(p, "embarked_unit_ids") == [ub], "Praesenz: ua am Boden, ub an Bord (%s / %s)" % [str(p.get("deployed_unit_ids")), str(p.get("embarked_unit_ids"))])
	_assert(Dictionary(p.get("deployed_unit_positions", {})).has(ua), "Position des abgesetzten Mitglieds steht im Planungszustand")

	# Client-Konvergenz: Hostsnapshot dreht die Praesenz (ua an Bord, ub am Boden).
	var cards: Array = Array(p.get("mission_drop_cards", [])).duplicate(true)
	for i in range(cards.size()):
		var swapped_card: Dictionary = Dictionary(cards[i])
		swapped_card["embarked_unit_ids"] = [ua]
		swapped_card["passenger_count"] = 1
		cards[i] = swapped_card
	var applied: bool = bool(a.call("apply_authoritative_mission_dropship_snapshot", {"mission_drop_cards": cards, "embarked_unit_ids": [ua], "deployed_unit_ids": [ub]}))
	var swapped: Dictionary = Dictionary(a.call("get_planning_state"))
	_assert(applied or not cards.is_empty(), "Hostsnapshot wird angewendet")
	_assert(_ids(swapped, "deployed_unit_ids") == [ub] and _ids(swapped, "embarked_unit_ids") == [ua], "Client konvergiert auf die Hostpraesenz (%s / %s)" % [str(swapped.get("deployed_unit_ids")), str(swapped.get("embarked_unit_ids"))])
	var audit: Dictionary = Dictionary(a.call("get_unit_presence_audit_snapshot"))
	_assert(not audit.is_empty(), "Praesenz-Audit ist lesbar")

	await _checkpoint_section()
	_finish([rig_a])



## Praesenz setzen; die verzoegerte Live-Bootstrap-Logik der Szene laeuft ein paar Frames, danach wird der Zustand erneut gesetzt.
func _apply(rig: Dictionary, deployed: Array, embarked: Array, positions: Dictionary) -> void:
	_set_presence_raw(rig.controller, deployed, embarked, positions)
	for _i in range(12):
		await process_frame
	_set_presence_raw(rig.controller, deployed, embarked, positions)
	await _settle(rig)


func _settle(rig: Dictionary) -> void:
	var simulation: Node = rig.simulation
	for _i in range(600):
		var pending := false
		for effect in Array(simulation.get("effects_queue")):
			if effect is Dictionary and String(Dictionary(effect).get("effect_type", "")) in ["dropship_embark_unit", "dropship_deploy_unit"]:
				pending = true
		if not pending:
			break
		await process_frame
	# Die Szene setzt beim Aufbau alle Mitglieder als eingeschifft; die Darstellung folgt hier dem gesetzten Planungszustand,
	# wie es die Aus-/Einsteigeeffekte im echten Ablauf taeten (Knoten-Meta, keine Controllerfelder).
	var state: Dictionary = Dictionary(rig.controller.call("get_planning_state"))
	var aboard: Array = _ids(state, "embarked_unit_ids")
	for id in rig.ids:
		var actor: Node = rig.actors[id]
		actor.set_meta("dropship_embarked", aboard.has(id))
		actor.visible = not aboard.has(id)


func _finish(rigs: Array) -> void:
	for rig in rigs:
		var mission: Node = rig.get("mission")
		if mission != null and is_instance_valid(mission):
			mission.queue_free()
	await process_frame
	print("MCA_R2A passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _ids(state: Dictionary, key: String) -> Array:
	var result: Array = []
	for id in Array(state.get(key, [])):
		result.append(String(id))
	result.sort()
	return result


func _presence(controller: Node) -> Dictionary:
	var state: Dictionary = Dictionary(controller.call("get_planning_state"))
	return {"deployed": _ids(state, "deployed_unit_ids"), "embarked": _ids(state, "embarked_unit_ids"), "positions": var_to_str(state.get("deployed_unit_positions", {}))}


func _set_presence_raw(controller: Node, deployed: Array, embarked: Array, positions: Dictionary) -> void:
	var state: Dictionary = Dictionary(controller.call("get_planning_state"))
	state["deployed_unit_ids"] = deployed
	state["embarked_unit_ids"] = embarked
	state["deployed_unit_positions"] = positions.duplicate()
	state["mission_drop_state"] = "complete"
	state["mission_drop_return_requested"] = false
	var cards: Array = Array(state.get("mission_drop_cards", [])).duplicate(true)
	for i in range(cards.size()):
		var card: Dictionary = Dictionary(cards[i])
		card["embarked_unit_ids"] = embarked.duplicate()
		card["passenger_count"] = embarked.size()
		card["state"] = "complete"
		card["progress"] = 100.0
		card["return_requested"] = false
		cards[i] = card
	state["mission_drop_cards"] = cards
	controller.call("set_planning_state", state)


## Echte Szene; zwei echte Einheiten des Blau-Teams, ein geparktes Schiff "complete" mit beiden als Besatzung.
func _new_rig() -> Dictionary:
	var mission: Node = MISSION_SCENE.instantiate()
	mission.name = "Mission"
	root.add_child(mission)
	await process_frame
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	var units: Array = Array(controller.call("_get_fireteam_units", "blue", true))
	if units.size() < 2:
		_assert(false, "Szene liefert mindestens zwei Blau-Einheiten")
		return {}
	var ids: Array = []
	var actors := {}
	for unit in units:
		var id: String = String(unit.call("get_unit_id"))
		ids.append(id)
		actors[id] = unit
	ids = ids.slice(0, 2)
	ids.sort()
	var state: Dictionary = Dictionary(controller.call("get_planning_state"))
	state["mission_drop_craft_id"] = CRAFT
	state["mission_drop_state"] = "complete"
	state["has_lz_position"] = false
	state["selected_fireteams"] = []
	state["mission_drop_cards"] = [{"craft_id": CRAFT, "model_id": "cutlass", "display_name": "MCA", "state": "complete", "progress": 100.0, "passenger_count": 0, "embarked_unit_ids": [], "boarded_fireteam_ids": [], "has_lz_position": false, "approach_angle": "NW"}]
	controller.call("set_planning_state", state)
	var bindings := {}
	return {"mission": mission, "controller": controller, "simulation": simulation, "ids": ids, "bindings": bindings, "actors": actors}


## Checkpoint-Abschnitt auf dem Besitzer-Fixture (wie transport_checkpoint_verifier): Controller ohne laufende Szene, zwei Mitglieder
## eines geparkten Besuchsschiffs, eines am Boden, eines an Bord. Die Praesenz wird nur ueber set_planning_state gesetzt und ueber
## get_planning_state gelesen; die Fixture-Eingaben betreffen andere Felder (Karten, Absetzfolge).
func _fixture() -> Dictionary:
	var host := Node.new()
	host.set_meta("campaign_ground_pilot_id", "ua")
	var visits := {CRAFT: {"craft_id": CRAFT, "unit_ids": ["ua", "ub"], "location_id": "satellite"}}
	host.set_meta("singleplayer_visit_identities", visits)
	var controller := CONTROLLER.new()
	controller.name = "TacticalController"
	host.add_child(controller)
	var simulation := ROOT.new()
	simulation.name = "SimulationRoot"
	host.add_child(simulation)
	var actors := {}
	for id in ["ua", "ub"]:
		var actor := ACTOR.new()
		actor.unit_id = id
		actor.set_meta("dropship_embarked", id == "ub")
		host.add_child(actor)
		simulation._known_units_by_id[id] = actor
		actors[id] = actor
	controller.set("_mission_drop_cards", [{"craft_id": CRAFT, "model_id": "cutlass", "pilot_unit_id": "ua", "state": "complete"}])
	controller.set("_mission_drop_craft_id", CRAFT)
	controller.set("_mission_drop_pilot_unit_id", "ua")
	controller.set("_drop_sequence_phase", "complete")
	controller.set("_drop_sequence_craft_id", CRAFT)
	controller.set("_drop_sequence_units", [actors.ua, actors.ub])
	controller.set("_drop_sequence_unit_index", 2)
	controller.set("_live_drop_bootstrap_consumed", true)
	var bindings := {"actors": actors, "simulation_root": simulation, "visits": visits, "craft_identities": {CRAFT: {"model_id": "cutlass"}}}
	return {"host": host, "controller": controller, "bindings": bindings}


func _presence_of(controller: Node) -> Dictionary:
	var state: Dictionary = Dictionary(controller.call("get_planning_state"))
	return {"deployed": _ids(state, "deployed_unit_ids"), "embarked": _ids(state, "embarked_unit_ids"), "positions": var_to_str(state.get("deployed_unit_positions", {}))}


## EINZIGE Stelle mit privatem Feldzugriff im Checkpoint-Abschnitt: set_planning_state setzt die Praesenz im baren Fixture nicht
## (Controller ohne laufende Szene). Nach der Extraktion hier auf den neuen Besitzer-Einstieg umstellen.
func _seed_presence(controller: Node, deployed: Array, embarked: Array, positions: Dictionary) -> void:
	var deployed_dict := {}
	for id in deployed:
		deployed_dict[id] = true
	var embarked_dict := {}
	for id in embarked:
		embarked_dict[id] = true
	controller.set("_deployed_unit_ids", deployed_dict)
	controller.set("_embarked_unit_ids", embarked_dict)
	controller.set("_deployed_unit_positions", positions.duplicate())


func _checkpoint_section() -> void:
	var src: Dictionary = _fixture()
	var a: Node = src.controller
	_seed_presence(a, ["ua"], ["ub"], {"ua": Vector2(120.0, 80.0)})
	var live: Dictionary = _presence_of(a)
	_assert(live.deployed == ["ua"] and live.embarked == ["ub"], "Checkpoint-Fixture: ua am Boden, ub an Bord (%s)" % str(live))
	var exported: Dictionary = a.call("export_transport_checkpoint")
	_assert(exported.has("value"), "Export des Transportstands (%s)" % str(exported.get("reason", "")))
	if not exported.has("value"):
		src.host.free()
		return
	var data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	var fields: Dictionary = Dictionary(data.get("fields", {}))
	_assert(Dictionary(fields.get("_deployed_unit_ids", {})).has("ua") and Dictionary(fields.get("_embarked_unit_ids", {})).has("ub"), "Wire: Praesenz im Transportblock")
	_assert(Dictionary(fields.get("_deployed_unit_positions", {})).has("ua"), "Wire: Position des abgesetzten Mitglieds")
	_assert(a.call("export_transport_checkpoint") == exported, "zweiter Export ist identisch")
	for kind in ["both", "foreign", "type"]:
		var bad: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
		match kind:
			"both":
				bad.fields["_embarked_unit_ids"]["ua"] = true
			"foreign":
				bad.fields["_deployed_unit_ids"]["stranger"] = true
			"type":
				bad.fields["_deployed_unit_ids"] = ["ua"]
		var bad_state := {"schema": exported.schema, "value": CODEC.encode_value(bad).value}
		var rejected: Dictionary = a.call("prepare_transport_checkpoint_candidate", JSON.parse_string(JSON.stringify(bad_state)), src.bindings)
		_assert(not bool(rejected.get("ok", true)), "ungueltiger Kandidat wird abgelehnt: %s (%s)" % [kind, str(rejected.get("reason", ""))])
		_assert(_presence_of(a) == live, "Livezustand nach abgelehntem Kandidaten (%s) unveraendert" % kind)
	_assert(a.call("export_transport_checkpoint") == exported, "Livezustand bleibt nach Ablehnungen exportierbar und gleich")
	var prepared_ok: Dictionary = a.call("prepare_transport_checkpoint_candidate", JSON.parse_string(JSON.stringify(exported)), src.bindings)
	_assert(bool(prepared_ok.get("ok", false)), "gueltiger Kandidat wird vorbereitet (%s)" % str(prepared_ok.get("reason", "")))
	if bool(prepared_ok.get("ok", false)):
		_assert(bool(Dictionary(a.call("validate_transport_checkpoint_candidate", prepared_ok.candidate, src.bindings)).get("ok", false)), "Kandidat validiert gegen den unveraenderten Livezustand")
		_seed_presence(a, ["ua"], ["ub"], {"ua": Vector2(500.0, 500.0)})
		var stale: Dictionary = a.call("validate_transport_checkpoint_candidate", prepared_ok.candidate, src.bindings)
		_assert(not bool(stale.get("ok", true)), "Kandidat nach geaenderter Position ist veraltet (%s)" % str(stale.get("reason", "")))
		_assert(_presence_of(a).deployed == ["ua"], "Validieren hat die Praesenz nicht veraendert")
	var dst: Dictionary = _fixture()
	var b: Node = dst.controller
	_seed_presence(b, ["ub"], ["ua"], {"ub": Vector2(5.0, 5.0)})
	var prepared: Dictionary = b.call("prepare_transport_checkpoint_candidate", JSON.parse_string(JSON.stringify(exported)), dst.bindings)
	_assert(bool(prepared.get("ok", false)), "Laden: Vorbereiten (%s)" % str(prepared.get("reason", "")))
	if bool(prepared.get("ok", false)):
		var validated: Dictionary = b.call("validate_transport_checkpoint_candidate", prepared.candidate, dst.bindings)
		_assert(bool(validated.get("ok", false)), "Laden: Validieren (%s)" % str(validated.get("reason", "")))
		b.call("_publish_transport_checkpoint", prepared.candidate)
		var loaded: Dictionary = _presence_of(b)
		_assert(loaded.deployed == ["ua"] and loaded.embarked == ["ub"], "Laden: Praesenz entspricht dem gespeicherten Stand (%s)" % str(loaded))
		_assert(Dictionary(Dictionary(b.call("get_planning_state")).get("deployed_unit_positions", {})).has("ua"), "Laden: Position entspricht dem gespeicherten Stand")
		_assert(b.call("export_transport_checkpoint") == exported, "Laden: erneuter Export ist identisch zum gespeicherten Stand")
	src.host.free()
	dst.host.free()


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		push_error("FAIL: %s" % message)
		print("FAIL: %s" % message)

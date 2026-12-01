extends SceneTree
## Missionscontroller-Aufteilung, Runde 2, Grenze R2b (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_R2B_2026_12_01.md):
## Absetzfolge (_drop_sequence_*, _parallel_drop_sequences_by_craft) auf dem Besitzer-Fixture (Controller ohne laufende Szene, wie
## transport_checkpoint_verifier). Der vollstaendige Anflug-/Landeweg mit mehreren Schiffen ist an der echten Szene mission_reactivity_test
## am Ausgangsstand nicht mehr startbar (Landeplatz-Freigabe verweigert, siehe Bericht); dafuer gibt es air_arrival_circle,
## campaign_active_mission_continue, pilot_aboard_save und die Polisa-Shuttle-Laeufe als Referenz.
## Beobachtet wird ueber export_/prepare_/validate_transport_checkpoint_* (Wire: primaere und parallele Sequenzen), _publish_transport_checkpoint
## (derselbe Einstieg wie campaign_active_scene_preflight.gd:160) und get_planning_state (Kartenzustand). Einzige private Zugriffsstelle fuer
## G5-Felder: _seed_sequences (Fixture-Aufbau). Nach der Extraktion dort auf den Besitzer-Einstieg umstellen.
## Abgedeckt: eine aktive (primaere) plus mehrere geparkte parallele Sequenzen im Export; kaputte Sequenz (Phase, Schluessel, Einheit,
## Doppelbesitz) wird abgelehnt und laesst den Livezustand unveraendert; Laden in frischen Controller ergibt identischen Export;
## Altstand ohne optionalen Schluessel arrival_mode; Laufzeitmessung von _update_drop_sequence und Export je Sequenzanzahl.
## Schlusszeile: MCA_R2B passed=N failed=M ; Messzeile: MCA_R2B_PERF ...

const CONTROLLER = preload("res://scripts/tests/mission_tactical_sandbox_controller.gd")
const ROOT = preload("res://scripts/core/simulation_root.gd")
const ACTOR = preload("res://scripts/npc/test_unit.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const POLISA_CRAFT = preload("res://scripts/mission/polisa_station_craft_runtime.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== MCA_R2B Absetzfolge (Besitzer-Fixture): Export, Ablehnung, Laden, Messung ===")
	_functional()
	_perf()
	print("MCA_R2B passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


## Fixture: Hauptschiff "craft" (aktive Sequenz, gelandet, Besatzung "crew") plus n geparkte Stationsschiffe "park_i" mit Pilot "pilot_i" an Bord.
func _fixture(parked: int) -> Dictionary:
	var host := Node.new()
	host.set_meta("campaign_ground_pilot_id", "crew")
	var visits := {"craft": {"craft_id": "craft", "unit_ids": ["crew"], "location_id": "satellite"}}
	var identities := {"craft": {"model_id": "cutlass"}}
	var controller := CONTROLLER.new()
	controller.name = "TacticalController"
	host.add_child(controller)
	var simulation := ROOT.new()
	simulation.name = "SimulationRoot"
	host.add_child(simulation)
	var actors := {}
	var crew := ACTOR.new()
	crew.unit_id = "crew"
	crew.set_meta("dropship_embarked", false)
	host.add_child(crew)
	simulation._known_units_by_id["crew"] = crew
	actors["crew"] = crew
	var cards: Array = [{"craft_id": "craft", "model_id": "cutlass", "pilot_unit_id": "crew", "state": "complete"}]
	var parallel := {}
	for i in range(parked):
		var craft_id := "park_%d" % i
		var pilot_id := "pilot_%d" % i
		var pilot := ACTOR.new()
		pilot.unit_id = pilot_id
		pilot.set_meta("dropship_embarked", true)
		host.add_child(pilot)
		simulation._known_units_by_id[pilot_id] = pilot
		actors[pilot_id] = pilot
		visits[craft_id] = {"craft_id": craft_id, "unit_ids": [], "location_id": "satellite"}
		identities[craft_id] = {"model_id": "buccaneer"}
		cards.append({"craft_id": craft_id, "model_id": "buccaneer", "pilot_unit_id": pilot_id, "state": "complete"})
		var sequence: Dictionary = POLISA_CRAFT.parked_sequence({"craft_id": craft_id, "model_id": "buccaneer", "craft_type": "fighter"}, {"position": Vector2(900 + 100 * i, 900), "pad_id": "pad_%d" % i})
		sequence["units"] = [pilot]
		sequence["embarked_unit_ids"] = {pilot_id: true}
		sequence["progress"] = 100.0
		sequence["service_reentry"] = true
		parallel[craft_id] = sequence
	host.set_meta("singleplayer_visit_identities", visits)
	_seed_sequences(controller, cards, parallel, crew)
	var bindings := {"actors": actors, "simulation_root": simulation, "visits": visits, "craft_identities": identities}
	return {"host": host, "controller": controller, "bindings": bindings}


## EINZIGE private Zugriffsstelle auf G5-Felder (und Karten-/Praesenzfelder als Fixture-Eingabe).
func _seed_sequences(controller: Node, cards: Array, parallel: Dictionary, crew: Node) -> void:
	controller.set("_mission_drop_cards", cards)
	controller.set("_mission_drop_craft_id", "craft")
	controller.set("_mission_drop_pilot_unit_id", "crew")
	controller.set("_deployed_unit_ids", {"crew": true})
	controller.set("_deployed_unit_positions", {"crew": Vector2.ZERO})
	controller.set("_embarked_unit_ids", _embarked_of(parallel))
	controller.set("_drop_sequence_phase", "complete")
	controller.set("_drop_sequence_craft_id", "craft")
	controller.set("_drop_sequence_units", [crew])
	controller.set("_drop_sequence_unit_index", 1)
	controller.set("_live_drop_bootstrap_consumed", true)
	controller.set("_parallel_drop_sequences_by_craft", parallel)


func _embarked_of(parallel: Dictionary) -> Dictionary:
	var result := {}
	for craft in parallel:
		for id in Dictionary(parallel[craft]).get("embarked_unit_ids", {}):
			result[id] = true
	return result


func _wire(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state))


func _functional() -> void:
	var src: Dictionary = _fixture(2)
	var a: Node = src.controller
	var exported: Dictionary = a.call("export_transport_checkpoint")
	_assert(exported.has("value"), "Export mit aktiver und zwei geparkten Sequenzen (%s)" % str(exported.get("reason", "")))
	if not exported.has("value"):
		src.host.free()
		return
	var data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	_assert(String(Dictionary(data.get("primary", {})).get("craft_id", "")) == "craft" and String(Dictionary(data.primary).get("phase", "")) == "complete", "Wire: aktive Sequenz (craft, complete)")
	_assert(Dictionary(data.get("parallel", {})).keys().size() == 2 and Dictionary(data.parallel).has("park_0") and Dictionary(data.parallel).has("park_1"), "Wire: zwei parallele Sequenzen je Schiff (%s)" % str(Dictionary(data.parallel).keys()))
	_assert(Array(Dictionary(data.parallel.park_0).get("unit_ids", [])) == ["pilot_0"] and Dictionary(Dictionary(data.parallel.park_0).get("embarked_unit_ids", {})).has("pilot_0"), "Wire: Einheiten der parallelen Sequenz als IDs, Pilot an Bord")
	_assert(a.call("export_transport_checkpoint") == exported, "zweiter Export ist identisch")

	for kind in ["phase", "missing_key", "foreign_unit", "duplicate_owner", "primary_craft"]:
		var bad: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
		match kind:
			"phase":
				bad.parallel["park_0"]["phase"] = "inbound"
			"missing_key":
				bad.parallel["park_1"].erase("lz_position")
			"foreign_unit":
				bad.parallel["park_0"]["unit_ids"] = ["stranger"]
			"duplicate_owner":
				bad.parallel["park_1"]["unit_ids"] = ["pilot_0"]
			"primary_craft":
				bad.primary["craft_id"] = "park_0"
		var bad_state := {"schema": exported.schema, "value": CODEC.encode_value(bad).value}
		var rejected: Dictionary = a.call("prepare_transport_checkpoint_candidate", _wire(bad_state), src.bindings)
		_assert(not bool(rejected.get("ok", true)), "kaputte Sequenz wird abgelehnt: %s (%s)" % [kind, str(rejected.get("reason", ""))])
		_assert(a.call("export_transport_checkpoint") == exported, "Livezustand nach abgelehnter Sequenz (%s) unveraendert" % kind)

	var old_data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	old_data.primary.erase("arrival_mode")
	var old_state := {"schema": exported.schema, "value": CODEC.encode_value(old_data).value}
	var dst_old: Dictionary = _fixture(2)
	var old_prepared: Dictionary = dst_old.controller.call("prepare_transport_checkpoint_candidate", _wire(old_state), dst_old.bindings)
	_assert(bool(old_prepared.get("ok", false)), "Altstand ohne arrival_mode wird angenommen (%s)" % str(old_prepared.get("reason", "")))

	var dst: Dictionary = _fixture(2)
	var b: Node = dst.controller
	var prepared: Dictionary = b.call("prepare_transport_checkpoint_candidate", _wire(exported), dst.bindings)
	_assert(bool(prepared.get("ok", false)), "Laden: Vorbereiten (%s)" % str(prepared.get("reason", "")))
	if bool(prepared.get("ok", false)):
		var validated: Dictionary = b.call("validate_transport_checkpoint_candidate", prepared.candidate, dst.bindings)
		_assert(bool(validated.get("ok", false)), "Laden: Validieren (%s)" % str(validated.get("reason", "")))
		b.call("_publish_transport_checkpoint", prepared.candidate)
		_assert(b.call("export_transport_checkpoint") == exported, "Laden: Export nach dem Laden ist identisch zum gespeicherten Stand")
		var cards: Array = Array(Dictionary(b.call("get_planning_state")).get("mission_drop_cards", []))
		_assert(cards.size() == 3, "Laden: drei Schiffskarten (%d)" % cards.size())
	src.host.free()
	dst.host.free()
	dst_old.host.free()


## Messung: Mikro-Benchmark des Absetzfolge-Schritts und des Exports je Anzahl geparkter Sequenzen (Mikrosekunden je Aufruf).
func _perf() -> void:
	for n in [0, 1, 4, 8]:
		var rig: Dictionary = _fixture(n)
		var c: Node = rig.controller
		var runs := 300
		var started := Time.get_ticks_usec()
		for _i in range(runs):
			c.call("_update_drop_sequence", 0.1)
		var step_us: float = float(Time.get_ticks_usec() - started) / float(runs)
		started = Time.get_ticks_usec()
		for _i in range(40):
			c.call("export_transport_checkpoint")
		var export_us: float = float(Time.get_ticks_usec() - started) / 40.0
		print("MCA_R2B_PERF parked=%d update_drop_sequence_us=%.1f export_checkpoint_us=%.1f" % [n, step_us, export_us])
		rig.host.free()


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		push_error("FAIL: %s" % message)
		print("FAIL: %s" % message)

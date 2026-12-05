extends SceneTree
## Missionscontroller-Aufteilung, Runde 2, Grenze R2c (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_R2C_2026_12_01.md):
## Missionsschiff-Karten und Auswahl (_mission_drop_*, _mission_drop_cards, _lz_position/_has_lz_position, _current_approach_*, _current_arrival_mode,
## _drop_ship_requested/_staged/_cooldown_remaining, _live_drop_bootstrap_consumed).
## Teil 1 (echte Szene mission_reactivity_test.tscn, nur oeffentliche Einstiege: set_/get_planning_state, apply_authoritative_dropship_command,
## apply_authoritative_mission_dropship_snapshot): Auswahl wechseln aendert den Kartenstand der anderen Schiffe nicht; LZ setzen/loeschen,
## Anflugwinkel/-stil/-art/Ankunft je Schiff; Snapshot ersetzt Karten und behaelt die lokale Auswahl.
## Teil 2 (Besitzer-Fixture wie transport_checkpoint_verifier): Checkpoint-Rundlauf der Karten samt Auswahlfeldern; kaputte Karte wird abgelehnt
## und laesst den Livezustand unveraendert. Einzige private Zugriffsstelle fuer R2c-Felder: _seed_cards (Fixture-Aufbau).
## Schlusszeile: MCA_R2C passed=N failed=M

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const CONTROLLER = preload("res://scripts/tests/mission_tactical_sandbox_controller.gd")
const ROOT = preload("res://scripts/core/simulation_root.gd")
const ACTOR = preload("res://scripts/npc/test_unit.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const POLISA_CRAFT = preload("res://scripts/mission/polisa_station_craft_runtime.gd")
const LZ1 := Vector2(320.0, 180.0)
const LZ2 := Vector2(704.0, 352.0)

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== MCA_R2C Schiffskarten und Auswahl ===")
	await _scene_section()
	_checkpoint_section()
	print("MCA_R2C passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _planning_cards(controller: Node) -> Array:
	return Array(Dictionary(controller.call("get_planning_state")).get("mission_drop_cards", []))


func _card(cards: Array, craft_id: String) -> Dictionary:
	for c in cards:
		if typeof(c) == TYPE_DICTIONARY and String(Dictionary(c).get("craft_id", "")) == craft_id:
			return Dictionary(c)
	return {}


## Vergleichsschluessel je Karte (Schiff, Zustand, LZ, Anflug); get_planning_state traegt zusaetzlich fluechtige Anzeigefelder.
func _card_key(cards: Array) -> String:
	var parts: Array = []
	for card in cards:
		var d: Dictionary = Dictionary(card)
		parts.append("%s|%s|%s|%s|%s|%s|%s|%s" % [d.get("craft_id", ""), d.get("state", ""), d.get("has_lz_position", false), var_to_str(d.get("lz_position", Vector2.ZERO)), d.get("approach_angle", ""), d.get("approach_style", ""), d.get("approach_path", ""), d.get("arrival_mode", "")])
	return ";".join(parts)


func _selected(controller: Node) -> String:
	return String(Dictionary(controller.call("get_planning_state")).get("mission_drop_craft_id", ""))


func _cmd(controller: Node, type: String, craft: String, team: String, extra: Dictionary = {}) -> bool:
	var command := {"command_type": type, "craft_id": craft, "fireteam_id": team}
	command.merge(extra, true)
	return bool(controller.call("apply_authoritative_dropship_command", command))


func _scene_section() -> void:
	var scene: Node = MISSION_SCENE.instantiate()
	root.add_child(scene)
	var client_scene: Node = MISSION_SCENE.instantiate()
	client_scene.name = "ClientMission"
	root.add_child(client_scene)
	await process_frame
	await process_frame
	var c: Node = scene.get_node("TacticalController")
	var client: Node = client_scene.get_node("TacticalController")
	var state: Dictionary = Dictionary(c.call("get_planning_state"))
	state["mission_drop_craft_id"] = "dropship_1"
	state["mission_drop_state"] = "waiting"
	state["has_lz_position"] = true
	state["lz_position"] = LZ1
	state["deployed_unit_ids"] = []
	state["deployed_unit_positions"] = {}
	state["mission_drop_cards"] = [
		{"craft_id": "dropship_1", "display_name": "Dropship 1", "state": "waiting", "progress": 100.0, "embarked_unit_ids": ["unit_alpha", "unit_bravo"], "boarded_fireteam_ids": ["blue"], "has_lz_position": true, "lz_position": LZ1, "approach_angle": "NW"},
		{"craft_id": "dropship_2", "display_name": "Dropship 2", "state": "waiting", "progress": 100.0, "embarked_unit_ids": ["unit_echo", "unit_foxtrot"], "boarded_fireteam_ids": ["gold"], "has_lz_position": true, "lz_position": LZ2, "approach_angle": "SE"},
	]
	c.call("set_planning_state", state)
	await process_frame
	_assert(_selected(c) == "dropship_1", "Start: Schiff 1 ausgewaehlt")
	var before2: Dictionary = _card(_planning_cards(c), "dropship_2")

	# Schiff 1 aendern: Stil, Ankunft; Schiff 2 bleibt unberuehrt.
	_assert(_cmd(c, "set_dropship_approach_style", "dropship_1", "blue", {"approach_style": "aggressiv"}), "Schiff 1: Anflugstil setzen")
	_assert(_cmd(c, "set_dropship_arrival_mode", "dropship_1", "blue", {"arrival_mode": "circle"}), "Schiff 1: Ankunft circle setzen")
	var cards: Array = _planning_cards(c)
	_assert(String(_card(cards, "dropship_1").get("approach_style", "")) == "aggressiv" and String(_card(cards, "dropship_1").get("arrival_mode", "")) == "circle", "Schiff 1 traegt Stil und Ankunft")
	_assert(String(_card(cards, "dropship_2").get("approach_style", "normal")) == String(before2.get("approach_style", "normal")) and String(_card(cards, "dropship_2").get("arrival_mode", "land")) == String(before2.get("arrival_mode", "land")), "Schiff 2 bleibt bei Aenderungen an Schiff 1 unveraendert")

	# MC4: Ein bestaetigter Befehl fuer Schiff 2 laesst die eigene Auswahl (Schiff 1) stehen; die Karten bleiben getrennt.
	_assert(_cmd(c, "set_dropship_approach_path", "dropship_2", "gold", {"approach_path": "tief"}), "Schiff 2: Anflugart setzen")
	_assert(_selected(c) == "dropship_1", "Auswahl bleibt auf Schiff 1 (%s)" % _selected(c))
	cards = _planning_cards(c)
	_assert(String(_card(cards, "dropship_2").get("approach_path", "")) == "tief" and String(_card(cards, "dropship_1").get("approach_style", "")) == "aggressiv" and String(_card(cards, "dropship_1").get("arrival_mode", "")) == "circle", "Auswahlwechsel aendert Schiff 1 nicht")
	var planning: Dictionary = Dictionary(c.call("get_planning_state"))
	_assert(Vector2(planning.get("lz_position", Vector2.ZERO)).is_equal_approx(LZ1), "Planungs-LZ bleibt bei der Auswahl (Schiff 1)")

	# LZ setzen und loeschen je Schiff.
	var new_lz := Vector2(500.0, 260.0)
	_assert(_cmd(c, "set_lz", "dropship_2", "gold", {"lz_position": new_lz, "approach_angle": "NE"}), "Schiff 2: LZ setzen")
	cards = _planning_cards(c)
	_assert(Vector2(_card(cards, "dropship_2").get("lz_position", Vector2.ZERO)).is_equal_approx(new_lz) and Vector2(_card(cards, "dropship_1").get("lz_position", Vector2.ZERO)).is_equal_approx(LZ1), "LZ von Schiff 2 neu, LZ von Schiff 1 unveraendert")
	_assert(_cmd(c, "clear_lz", "dropship_2", "gold"), "Schiff 2: LZ loeschen")
	cards = _planning_cards(c)
	_assert(not bool(_card(cards, "dropship_2").get("has_lz_position", true)) and bool(_card(cards, "dropship_1").get("has_lz_position", false)), "LZ geloescht nur bei Schiff 2")
	_assert(bool(Dictionary(c.call("get_planning_state")).get("has_lz_position", false)), "Planungszustand: ausgewaehltes Schiff 1 behaelt seinen LZ")
	_assert(_cmd(c, "set_dropship_approach", "dropship_1", "blue", {"approach_angle": "SW"}), "Schiff 1: Anflugwinkel setzen")
	_assert(_selected(c) == "dropship_1" and String(_card(_planning_cards(c), "dropship_1").get("approach_angle", "")) == "SW", "Auswahl zurueck auf Schiff 1, Winkel SW")
	planning = Dictionary(c.call("get_planning_state"))
	_assert(Vector2(planning.get("lz_position", Vector2.ZERO)).is_equal_approx(LZ1) and bool(planning.get("has_lz_position", false)), "Planungs-LZ folgt zurueck auf Schiff 1")

	# Snapshot ersetzt Karten und behaelt die lokale Auswahl (zweite Szene als Client).
	client.call("set_planning_state", state)
	await process_frame
	var host_cards: Array = _planning_cards(c).duplicate(true)
	var changed: Array = []
	for card in host_cards:
		var copy: Dictionary = Dictionary(card).duplicate(true)
		if String(copy.get("craft_id", "")) == "dropship_2":
			copy["has_lz_position"] = true
			copy["lz_position"] = Vector2(640.0, 128.0)
			copy["approach_style"] = "vorsichtig"
		changed.append(copy)
	_cmd(client, "set_dropship_approach", "dropship_2", "gold", {"approach_angle": "SE"})
	var local_selection: String = _selected(client)
	client.call("apply_authoritative_mission_dropship_snapshot", {"mission_drop_cards": changed, "embarked_unit_ids": [], "deployed_unit_ids": []})
	var client_cards: Array = _planning_cards(client)
	_assert(Vector2(_card(client_cards, "dropship_2").get("lz_position", Vector2.ZERO)).is_equal_approx(Vector2(640.0, 128.0)) and String(_card(client_cards, "dropship_2").get("approach_style", "")) == "vorsichtig", "Snapshot ersetzt die Karte von Schiff 2 beim Client")
	_assert(Vector2(_card(client_cards, "dropship_1").get("lz_position", Vector2.ZERO)).is_equal_approx(Vector2(_card(host_cards, "dropship_1").get("lz_position", Vector2.ZERO))) and String(_card(client_cards, "dropship_1").get("approach_style", "")) == String(_card(host_cards, "dropship_1").get("approach_style", "")), "Snapshot uebernimmt Schiff 1 vom Host")
	_assert(_selected(client) == local_selection, "Snapshot behaelt die lokale Auswahl (%s)" % _selected(client))
	scene.queue_free()
	client_scene.queue_free()
	await process_frame


## Fixture: Hauptschiff "craft" (gelandet, Besatzung "crew") plus ein geparktes Stationsschiff "park_0" mit Pilot an Bord.
func _fixture() -> Dictionary:
	var host := Node.new()
	host.set_meta("campaign_ground_pilot_id", "crew")
	var visits := {"craft": {"craft_id": "craft", "unit_ids": ["crew"], "location_id": "satellite"}, "park_0": {"craft_id": "park_0", "unit_ids": [], "location_id": "satellite"}}
	var identities := {"craft": {"model_id": "cutlass"}, "park_0": {"model_id": "buccaneer"}}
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
	var pilot := ACTOR.new()
	pilot.unit_id = "pilot_0"
	pilot.set_meta("dropship_embarked", true)
	host.add_child(pilot)
	simulation._known_units_by_id["pilot_0"] = pilot
	actors["pilot_0"] = pilot
	host.set_meta("singleplayer_visit_identities", visits)
	var cards: Array = [
		{"craft_id": "craft", "model_id": "cutlass", "pilot_unit_id": "crew", "state": "complete", "has_lz_position": true, "lz_position": Vector2(10.0, 20.0), "approach_angle": "SW", "approach_style": "aggressiv", "approach_path": "tief", "arrival_mode": "circle"},
		{"craft_id": "park_0", "model_id": "buccaneer", "pilot_unit_id": "pilot_0", "state": "complete", "has_lz_position": false},
	]
	var sequence: Dictionary = POLISA_CRAFT.parked_sequence({"craft_id": "park_0", "model_id": "buccaneer", "craft_type": "fighter"}, {"position": Vector2(900, 900), "pad_id": "pad_0"})
	sequence["units"] = [pilot]
	sequence["embarked_unit_ids"] = {"pilot_0": true}
	sequence["progress"] = 100.0
	sequence["service_reentry"] = true
	_seed_cards(controller, cards, {"park_0": sequence}, crew)
	controller.call("_load_approach_choice_from_selected_card")
	# Die Folgeflugwahl SE unterscheidet sich absichtlich vom laufenden Flug NW.
	controller.set("_current_approach_index", 3)
	var bindings := {"actors": actors, "simulation_root": simulation, "visits": visits, "craft_identities": identities}
	return {"host": host, "controller": controller, "bindings": bindings}


## EINZIGE private Zugriffsstelle auf R2c-Felder (und Praesenz-/Sequenzfelder als Fixture-Eingabe).
func _seed_cards(controller: Node, cards: Array, parallel: Dictionary, crew: Node) -> void:
	controller.set("_mission_drop_cards", cards)
	controller.set("_mission_drop_craft_id", "craft")
	controller.set("_mission_drop_pilot_unit_id", "crew")
	controller.set("_has_lz_position", true)
	controller.set("_lz_position", Vector2(10.0, 20.0))
	controller.set("_deployed_unit_ids", {"crew": true})
	controller.set("_deployed_unit_positions", {"crew": Vector2.ZERO})
	controller.set("_embarked_unit_ids", {"pilot_0": true})
	controller.set("_drop_sequence_phase", "complete")
	controller.set("_drop_sequence_craft_id", "craft")
	controller.set("_drop_sequence_units", [crew])
	controller.set("_drop_sequence_unit_index", 1)
	controller.set("_live_drop_bootstrap_consumed", true)
	controller.set("_parallel_drop_sequences_by_craft", parallel)


func _wire(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state))


func _checkpoint_section() -> void:
	var src: Dictionary = _fixture()
	var a: Node = src.controller
	var cards_before: Array = Array(a.get("_mission_drop_cards")).duplicate(true)
	var progress_before: float = float(a.get("_mission_drop_progress"))
	var exported: Dictionary = a.call("export_transport_checkpoint")
	_assert(Array(a.get("_mission_drop_cards")) == cards_before and float(a.get("_mission_drop_progress")) == progress_before, "Export veraendert weder Karten noch Fortschritt")
	_assert(exported.has("value"), "Export mit zwei Schiffskarten (%s)" % str(exported.get("reason", "")))
	if not exported.has("value"):
		src.host.free()
		return
	var data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	var fields: Dictionary = Dictionary(data.get("fields", {}))
	_assert(Array(fields.get("_mission_drop_cards", [])).size() == 2 and String(fields.get("_mission_drop_craft_id", "")) == "craft", "Wire: zwei Karten und Auswahl 'craft'")
	_assert(bool(fields.get("_has_lz_position", false)) and Vector2(fields.get("_lz_position", Vector2.ZERO)).is_equal_approx(Vector2(10.0, 20.0)), "Wire: LZ der Auswahl")
	_assert(a.call("export_transport_checkpoint") == exported, "zweiter Export ist identisch")
	var live_cards: Array = _planning_cards(a)
	var after_read: Dictionary = a.call("export_transport_checkpoint")
	_planning_cards(a)
	_assert(after_read == exported and a.call("export_transport_checkpoint") == exported, "Transportexport bleibt nach einer und zwei Planungsabfragen gleich")
	_assert(Array(a.get("_mission_drop_cards")) == cards_before and float(a.get("_mission_drop_progress")) == progress_before, "Planungsabfrage veraendert weder Karten noch Fortschritt")
	_assert(String(_card(live_cards, "craft").get("approach_angle", "")) == "NW" and String(Dictionary(a.call("get_planning_state")).get("approach_angle", "")) == "SE", "Karte zeigt laufenden Flug NW und Folgeflugwahl bleibt SE")
	var switching: Dictionary = _fixture()
	var sc: Node = switching.controller
	_assert(bool(sc.call("_select_mission_dropship_craft", "park_0", false, false)) and bool(sc.call("_select_mission_dropship_craft", "craft", false, false)) and String(Dictionary(sc.call("get_planning_state")).get("approach_angle", "")) == "SE", "Schiff wechseln und zurueck behaelt die Folgeflugwahl")
	switching.host.free()
	var flying: Dictionary = _fixture()
	var fc: Node = flying.controller
	fc.set("_drop_sequence_phase", "inbound")
	fc.set("_drop_sequence_position", Vector2(-100.0, -50.0))
	fc.set("_drop_sequence_lz_position", Vector2(10.0, 20.0))
	var flying_cards: Array = Array(fc.get("_mission_drop_cards")).duplicate(true)
	var flying_progress: float = float(fc.get("_mission_drop_progress"))
	var flight_planning: Dictionary = fc.call("get_planning_state")
	fc.call("get_planning_state")
	_assert(Array(fc.get("_mission_drop_cards")) == flying_cards and float(fc.get("_mission_drop_progress")) == flying_progress, "Zwei HUD-Abfragen waehrend des Anflugs veraendern keinen Transportzustand")
	_assert(String(_card(flight_planning.mission_drop_cards, "craft").get("approach_angle", "")) == "NW" and String(flight_planning.approach_angle) == "SE", "Aktiver Anflug zeigt Flugwinkel NW und Folgeflugwinkel SE")
	_assert(not Dictionary(fc.call("export_transport_checkpoint")).has("value"), "Checkpoint bleibt waehrend Anflug gesperrt")
	flying.host.free()
	a.set("_mission_drop_pilot_unit_id", "unbekannter_pilot")
	var invalid_cards: Array = Array(a.get("_mission_drop_cards")).duplicate(true)
	var invalid_export: Dictionary = a.call("export_transport_checkpoint")
	_assert(not invalid_export.has("value") and Array(a.get("_mission_drop_cards")) == invalid_cards and a.get("_mission_drop_pilot_unit_id") == "unbekannter_pilot", "Ungueltiger Pilot wird beim Export ohne Liveaenderung abgelehnt")
	a.set("_mission_drop_pilot_unit_id", "crew")
	for kind in ["dup_card", "no_craft", "pending_state", "type", "next_angle"]:
		var bad: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
		match kind:
			"dup_card":
				bad.fields["_mission_drop_cards"].append(bad.fields["_mission_drop_cards"][0].duplicate(true))
			"no_craft":
				bad.fields["_mission_drop_cards"][1].erase("craft_id")
			"pending_state":
				bad.fields["_mission_drop_cards"][1]["state"] = "inbound"
			"type":
				bad.fields["_mission_drop_craft_id"] = 5
			"next_angle":
				bad.fields["_mission_drop_cards"][0]["next_approach_angle"] = "nicht_gueltig"
		var bad_state := {"schema": exported.schema, "value": CODEC.encode_value(bad).value}
		var rejected: Dictionary = a.call("prepare_transport_checkpoint_candidate", _wire(bad_state), src.bindings)
		_assert(not bool(rejected.get("ok", true)), "kaputte Karte wird abgelehnt: %s (%s)" % [kind, str(rejected.get("reason", ""))])
		_assert(a.call("export_transport_checkpoint") == after_read, "Livezustand nach abgelehnter Karte (%s) exportiert unveraendert" % kind)
		_assert(_card_key(_planning_cards(a)) == _card_key(live_cards), "Kartenzustand nach abgelehnter Karte (%s) unveraendert" % kind)
	# Laden: Ziel mit abweichender Auswahl und anderen Karten.
	var dst: Dictionary = _fixture()
	var b: Node = dst.controller
	var other: Dictionary = Dictionary(b.call("get_planning_state"))
	other["mission_drop_craft_id"] = "park_0"
	b.call("set_planning_state", other)
	var prepared: Dictionary = b.call("prepare_transport_checkpoint_candidate", _wire(exported), dst.bindings)
	_assert(bool(prepared.get("ok", false)), "Laden: Vorbereiten (%s)" % str(prepared.get("reason", "")))
	if bool(prepared.get("ok", false)):
		var prior_angle: int = int(b.get("_current_approach_index"))
		b.set("_current_approach_index", (prior_angle + 1) % 4)
		_assert(not bool(Dictionary(b.call("validate_transport_checkpoint_candidate", prepared.candidate, dst.bindings)).get("ok", true)), "Vorbereiteter Checkpoint erkennt zwischenzeitlich geaenderte Folgeflugwahl")
		b.set("_current_approach_index", prior_angle)
		var validated: Dictionary = b.call("validate_transport_checkpoint_candidate", prepared.candidate, dst.bindings)
		_assert(bool(validated.get("ok", false)), "Laden: Validieren (%s)" % str(validated.get("reason", "")))
		b.call("_publish_transport_checkpoint", prepared.candidate)
		_assert(b.call("export_transport_checkpoint") == exported, "Laden: erneuter Export ist identisch")
		# Anflugwahl-Fix (MISSIONSSCHIFF_KARTEN_ARBEITSKOPIE_2026_12_01.md, Schritt A): Stil/Anflugart/Ankunft der ausgewaehlten Karte kommen nach dem
		# Laden aus der GESPEICHERTEN Karte. Die Fixture laesst die Arbeitskopie der Quelle auf dem Standard, waehrend die gespeicherte Karte
		# aggressiv/tief/circle traegt; frueher war "dieselben Karten wie live_cards" nur gruen, weil das Laden diese Wahl verwarf.
		# Alles Uebrige (Zustand, LZ, Winkel aus der Absetzfolge, geparkte Schiffe) bleibt wie in der Quelle.
		var expected_cards: Array = []
		for live_card in live_cards:
			var expected: Dictionary = Dictionary(live_card).duplicate(true)
			if String(expected.get("craft_id", "")) == "craft":
				var stored: Dictionary = _card(Array(fields.get("_mission_drop_cards", [])), "craft")
				for key in ["approach_style", "approach_path", "arrival_mode"]:
					expected[key] = stored.get(key, "")
			expected_cards.append(expected)
		_assert(_card_key(_planning_cards(b)) == _card_key(expected_cards), "Laden: get_planning_state liefert dieselben Karten, Anflugwahl aus der gespeicherten Karte")
		_assert(String(_card(_planning_cards(b), "craft").get("arrival_mode", "")) == "circle" and String(_card(_planning_cards(b), "craft").get("approach_style", "")) == "aggressiv", "Laden: Anflugwahl der ausgewaehlten Karte bleibt erhalten")
		_assert(_selected(b) == "craft", "Laden: Auswahl wie gespeichert (%s)" % _selected(b))
		_assert(String(Dictionary(b.call("get_planning_state")).get("approach_angle", "")) == "SE", "Laden: Folgeflugwahl SE bleibt unabhaengig vom laufenden Winkel NW erhalten")
	# Altstand ohne Kartenzusatzfelder (approach_style/path/arrival_mode) laedt.
	var old_data: Dictionary = Dictionary(CODEC.decode_value(exported.value).value)
	for k in ["approach_style", "approach_path", "arrival_mode", "next_approach_angle"]:
		old_data.fields["_mission_drop_cards"][0].erase(k)
	var old_state := {"schema": exported.schema, "value": CODEC.encode_value(old_data).value}
	var dst_old: Dictionary = _fixture()
	var old_prepared: Dictionary = dst_old.controller.call("prepare_transport_checkpoint_candidate", _wire(old_state), dst_old.bindings)
	_assert(bool(old_prepared.get("ok", false)), "Altstand ohne optionale Kartenfelder wird angenommen (%s)" % str(old_prepared.get("reason", "")))
	if old_prepared.get("ok", false):
		dst_old.controller.call("_publish_transport_checkpoint", old_prepared.candidate)
		_assert(String(Dictionary(dst_old.controller.call("get_planning_state")).get("approach_angle", "")) == String(old_data.fields._mission_drop_cards[0].approach_angle), "Altstand ohne Folgeflugwinkel nutzt den gespeicherten Kartenwinkel")
	src.host.free()
	dst.host.free()
	dst_old.host.free()


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		push_error("FAIL: %s" % message)
		print("FAIL: %s" % message)

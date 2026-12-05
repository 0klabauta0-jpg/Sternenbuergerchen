extends SceneTree
## MC4/MC7/TIMEOUT-Zeile/Punkt 6 (docs/tasks/MC_REST_MC2_MC4_MC7_MC8_2026_12_05.md).
## MC4: Befehl eines Mitspielers fuer Schiff B schaltet die eigene Auswahl nicht um.
## TIMEOUT: Abgelaufener Truppbefehl setzt die Befehlszeile. MC7: Ausmustern leert die Schiffsidentitaet.
## P6: Snapshot-Vertrag reicht next_has_lz_position / next_lz_position / next_drop_ship_staged durch.
## Schlusszeile: MC_REST passed=N failed=M
const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const CARDS = preload("res://scripts/mission/mission_dropship_cards_state.gd")
const CONTRACT = preload("res://scripts/multiplayer/multiplayer_snapshot_contract.gd")
const LZ1 := Vector2(320.0, 180.0)
const LZ2 := Vector2(704.0, 352.0)
var _passed := 0
var _failed := 0

func _init() -> void:
	call_deferred("_run")

func _assert(ok: bool, label: String) -> void:
	if ok: _passed += 1
	else: _failed += 1
	print("PASS " if ok else "FAIL ", label)

func _selected(c: Node) -> String:
	return String(Dictionary(c.call("get_planning_state")).get("mission_drop_craft_id", ""))

func _run() -> void:
	var scene: Node = MISSION_SCENE.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var c: Node = scene.get_node("TacticalController")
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
	# MC4
	var ok4: bool = bool(c.call("apply_authoritative_dropship_command", {"command_type": "set_dropship_approach_path", "craft_id": "dropship_2", "fireteam_id": "gold", "approach_path": "tief"}))
	_assert(ok4, "MC4: Befehl fuer Schiff 2 wird angewendet")
	_assert(_selected(c) == "dropship_1", "MC4: eigene Auswahl bleibt Schiff 1 (%s)" % _selected(c))
	var cards: Array = Array(Dictionary(c.call("get_planning_state")).get("mission_drop_cards", []))
	var tiefe := ""
	for card in cards:
		if Dictionary(card).get("craft_id", "") == "dropship_2": tiefe = String(Dictionary(card).get("approach_path", ""))
	_assert(tiefe == "tief", "MC4: Wirkung liegt auf der Karte von Schiff 2 (%s)" % tiefe)
	_assert(bool(Dictionary(c.call("get_planning_state")).get("has_lz_position", false)) and Vector2(Dictionary(c.call("get_planning_state")).get("lz_position", Vector2.ZERO)).is_equal_approx(LZ1), "MC4: Planungs-LZ bleibt die von Schiff 1")
	_assert(bool(c.call("apply_authoritative_dropship_command", {"command_type": "set_dropship_approach", "craft_id": "dropship_1", "fireteam_id": "blue", "approach_angle": "SW"})) and _selected(c) == "dropship_1", "MC4: Befehl fuer das eigene gewaehlte Schiff bleibt wie bisher")
	# TIMEOUT
	var receipts = c.get("_network_command_receipts")
	c.set("_last_command_text", "AWAITING INPUT")
	receipts.begin_fireteam("alpha", {"command_id": "fireteam:1", "command_type": "move"})
	c.call("_advance_network_dropship_pending", 9.0)
	_assert(String(c.get("_last_command_text")) == "MOVE ALPHA HOST TIMEOUT", "TIMEOUT: Befehlszeile meldet Truppablauf (%s)" % str(c.get("_last_command_text")))
	# MC7
	var cs = CARDS.new()
	cs.craft_id = "x"; cs.display_name = "N"; cs.title_text = "T"; cs.pilot_text = "P"; cs.pilot_unit_id = "pu"; cs.pilot_display_name = "PD"; cs.passenger_count = 3; cs.requested = true
	cs.clear_selection_after_retire()
	_assert(cs.display_name == "" and cs.title_text == "" and cs.pilot_text == "" and cs.pilot_unit_id == "" and cs.pilot_display_name == "" and cs.passenger_count == 0 and not cs.requested and cs.craft_id == "", "MC7: Ausmustern leert Identitaet, Passagiere, Anforderung")
	# Punkt 6
	var contract = CONTRACT.new()
	var norm: Array = contract.call("_normalize_mission_drop_cards", [{"craft_id": "a", "approach_angle": "NW", "next_approach_angle": "SE", "next_has_lz_position": true, "next_lz_position": Vector2(5, 6), "next_drop_ship_staged": false}])
	var n: Dictionary = norm[0]
	_assert(bool(n.get("next_has_lz_position", false)) and n.has("next_lz_position") and n.has("next_drop_ship_staged") and not bool(n.get("next_drop_ship_staged", true)), "P6: Vertrag reicht die next_*-Schluessel durch")
	var plain: Dictionary = Dictionary(contract.call("_normalize_mission_drop_cards", [{"craft_id": "a", "approach_angle": "NW"}])[0])
	_assert(not plain.has("next_has_lz_position") and not plain.has("next_lz_position") and not plain.has("next_drop_ship_staged"), "P6: ohne Folge keine next_*-Schluessel")
	scene.queue_free()
	print("MC_REST passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

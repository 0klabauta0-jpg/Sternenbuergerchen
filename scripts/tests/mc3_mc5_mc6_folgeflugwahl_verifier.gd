extends "res://scripts/tests/mca_r2c_dropship_cards_verifier.gd"
## MC3/MC5/MC6 (docs/tasks/MC3_MC5_MC6_FOLGEFLUGWAHL_2026_12_05.md): Folgeflugwahl je Schiff mit laufender Absetzfolge.
## MC3: next_approach_angle wird beim Ende der Folge auch fuer ein NICHT gewaehltes Schiff uebernommen und geloescht.
## MC5: Landezone und Bereitstellung der Folgeflugwahl (wie der Winkel) ueberstehen A->B->A.
## MC6: Die Karte eines Schiffs mit Parallelfolge traegt nicht die Restzeit des gewaehlten Schiffs.
## Aufbau wie review_r06_checkpoint_verifier (Fixture ohne 3D-Szene). Schlusszeile: MC3_MC5_MC6 passed=N failed=M

const NEW_LZ := Vector2(500.0, 400.0)


func _run() -> void:
	_mc3()
	_mc5()
	_mc6()
	print("MC3_MC5_MC6 passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)


func _raw_card(controller: Node, craft_id: String) -> Dictionary:
	return _card(Array(controller.get("_mission_drop_cards")), craft_id)


func _mc3() -> void:
	var f: Dictionary = _fixture()
	var c: Node = f.controller
	# Folgeflugwahl SE (Fixture); Schiff "craft" fliegt (Rueckflug) im Hintergrund, Schiff "park_0" wird gewaehlt.
	c.set("_drop_sequence_phase", "outbound")
	_assert(bool(c.call("_select_mission_dropship_craft", "park_0", false, false)), "MC3: Wechsel auf park_0")
	var parked: Dictionary = _raw_card(c, "craft")
	_assert(String(parked.get("next_approach_angle", "")) == "SE", "MC3: Karte des nicht gewaehlten Schiffs traegt die Folgeflugwahl SE (%s)" % str(parked.get("next_approach_angle", "")))
	var sequence: Dictionary = Dictionary(Dictionary(c.get("_parallel_drop_sequences_by_craft")).get("craft", {})).duplicate(true)
	_assert(not sequence.is_empty(), "MC3: Folge von craft laeuft parallel")
	c.call("_complete_parallel_drop_sequence_return", sequence, Vector2.ZERO)
	var ended: Dictionary = _raw_card(c, "craft")
	_assert(not ended.has("next_approach_angle"), "MC3: nach Ende der Folge ist next_approach_angle geloescht")
	_assert(String(ended.get("approach_angle", "")) == "SE", "MC3: approach_angle uebernimmt die Folgeflugwahl (%s)" % str(ended.get("approach_angle", "")))
	f.host.free()


func _mc5() -> void:
	var f: Dictionary = _fixture()
	var c: Node = f.controller
	# Der Spieler waehlt fuer den naechsten Flug von "craft" eine andere Landezone, Stil und Bereitstellung, waehrend die Folge laeuft.
	c.set("_lz_position", NEW_LZ)
	c.set("_has_lz_position", true)
	c.set("_current_approach_style", "vorsichtig")
	c.set("_drop_ship_staged", false)
	c.set("_drop_ship_requested", false)
	_assert(bool(c.call("_select_mission_dropship_craft", "park_0", false, false)) and bool(c.call("_select_mission_dropship_craft", "craft", false, false)), "MC5: Wechsel A->B->A")
	_assert(String(Dictionary(c.call("get_planning_state")).get("approach_angle", "")) == "SE", "MC5: Winkel ueberlebt")
	_assert(String(c.get("_current_approach_style")) == "vorsichtig", "MC5: Stil ueberlebt (%s)" % str(c.get("_current_approach_style")))
	_assert(bool(c.get("_has_lz_position")) and Vector2(c.get("_lz_position")).is_equal_approx(NEW_LZ), "MC5: Landezone ueberlebt (%s)" % str(c.get("_lz_position")))
	_assert(not bool(c.get("_drop_ship_staged")), "MC5: Bereitstellung (nicht bereitgestellt) ueberlebt")
	f.host.free()


func _mc6() -> void:
	var f: Dictionary = _fixture()
	var c: Node = f.controller
	var cards: Array = Array(c.get("_mission_drop_cards"))
	for card in cards:
		if Dictionary(card).get("craft_id", "") == "park_0":
			Dictionary(card)["eta_seconds"] = 42
	c.set("_mission_drop_cards", cards)
	c.set("_mission_drop_eta_seconds", 7)
	var planning: Dictionary = c.call("get_planning_state")
	_assert(int(_card(Array(planning.mission_drop_cards), "park_0").get("eta_seconds", -1)) == 42, "MC6: Karte der Parallelfolge behaelt ihre Restzeit (%s)" % str(_card(Array(planning.mission_drop_cards), "park_0").get("eta_seconds", -1)))
	_assert(int(_card(Array(planning.mission_drop_cards), "craft").get("eta_seconds", -1)) == 7, "MC6: gewaehltes Schiff traegt seine Restzeit")
	f.host.free()

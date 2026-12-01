extends SceneTree
## MCA-R2b (01.12.2026): Owner-Tests ohne Szene fuer MissionDropSequenceState (aktive + parallele Absetzfolge).
## Schlusszeile: MCA_R2B_DROP_SEQUENCE passed=N failed=M
const STATE = preload("res://scripts/mission/mission_drop_sequence_state.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_test_lifecycle()
	_test_units_and_embarked()
	_test_tick_and_circle()
	_test_capture_and_clear()
	_test_parallel()
	print("MCA_R2B_DROP_SEQUENCE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		print("FAIL ", label)


func _test_lifecycle() -> void:
	var s = STATE.new()
	_check(not s.is_active() and s.fireteam_name == "ALL" and s.arrival_mode == "land" and s.approach_angle == "NW" and s.tick_position == Vector2.INF, "Ausgangswerte wie Controllerfelder")
	var embarked := {"a": true, "b": true}
	s.prepare("  ", "Dropship", Vector2(10, 20), "SE", "circle", embarked)
	_check(s.craft_id == "mission_drop_sequence" and s.display_name == "Dropship" and s.lz_position == Vector2(10, 20) and s.approach_angle == "SE" and s.arrival_mode == "circle" and is_same(s.embarked_unit_ids, embarked), "prepare mit Rueckfall-craft_id, ohne Kopie")
	s.prepare(" blue ", "Blau", Vector2.ZERO, "NW", "land", {})
	_check(s.craft_id == "blue", "prepare normalisiert craft_id")
	s.timer = 3.0
	s.unit_index = 2
	var units := ["u1", "u2"]
	s.start(units, "BLUE", {"u1": true, "u2": true}, Vector2(100, 0))
	_check(s.phase == "inbound" and is_same(s.units, units) and s.unit_index == 0 and s.timer == 0.0 and not s.visual_only and s.position == Vector2(100, 0) and s.fireteam_name == "BLUE", "start setzt Anflug")
	_check(s.is_active() and s.is_active_for_craft(" blue ") and not s.is_active_for_craft("") and not s.is_active_for_craft("gold"), "aktiv fuer Schiff")
	s.timer = 1.0
	s.set_phase("landed")
	_check(s.phase == "landed" and s.timer == 0.0, "Phasenwechsel setzt Timer zurueck")
	s.hex_admission = {"pending_unit_id": "x"}
	s.begin_unloading(["u3"], {"u3": true})
	_check(s.phase == "unloading" and s.units == ["u3"] and s.unit_index == 0 and s.hex_admission.is_empty() and s.timer == 0.0 and s.embarked_unit_ids == {"u3": true}, "Hex-Ausstieg beginnt")
	_check(s.advance_unit_index() == 0 and s.unit_index == 1, "advance_unit_index liefert alten Index")
	s.apply_hex_progress(4, {"z": true}, {"pending_unit_id": "z"})
	_check(s.unit_index == 4 and s.embarked_unit_ids == {"z": true} and s.hex_admission == {"pending_unit_id": "z"}, "Hex-Fortschritt")


func _test_units_and_embarked() -> void:
	var s = STATE.new()
	s.start(["a"], "ALL", {}, Vector2.ZERO)
	s.add_unit("b")
	s.add_unit("b")
	_check(s.units == ["a", "b"], "add_unit ohne Doppel")
	var before = s.units
	s.remove_unit("a")
	_check(s.units == ["b"] and is_same(before, s.units), "remove_unit in place")
	s.set_units(["c"])
	_check(s.units == ["c"], "set_units")
	s.add_embarked("c")
	s.remove_embarked("c")
	s.remove_embarked("nope")
	_check(s.embarked_unit_ids.is_empty(), "embarked add/remove")


func _test_tick_and_circle() -> void:
	var s = STATE.new()
	s.position = Vector2(5, 5)
	s.mark_tick_start()
	s.position = Vector2(8, 5)
	s.mark_tick_end(12.5)
	_check(s.prev_position == Vector2(5, 5) and s.tick_position == Vector2(8, 5) and s.step_limit == 12.5, "Tick-Interpolation")
	s.set_position(Vector2.ONE)
	_check(s.position == Vector2.ONE, "set_position")
	s.arrival_mode = "circle"
	s.refuse_circle("no_fuel", "Kreisen nicht möglich")
	_check(s.arrival_mode == "land" and s.circle_reason == "no_fuel" and s.circle_note == "Kreisen nicht möglich", "Kreisen abgelehnt")
	s.clear_circle_note()
	_check(s.circle_note == "" and s.circle_reason == "no_fuel", "Satz geloescht, Grund bleibt")


func _test_capture_and_clear() -> void:
	var s = STATE.new()
	var embarked := {"a": true}
	s.prepare("blue", "Blau", Vector2(1, 2), "SW", "land", embarked)
	s.start(["a"], "BLUE", embarked, Vector2(3, 4))
	s.hex_admission = {"pending_unit_id": "a"}
	var captured: Dictionary = s.capture("Touchdown")
	var keys := ["phase", "units", "unit_index", "hex_admission", "timer", "position", "fireteam_name", "visual_only", "arrival_mode", "craft_id", "display_name", "lz_position", "approach_angle", "embarked_unit_ids", "card_feedback_text"]
	_check(captured.keys() == keys, "capture: Schluessel und Reihenfolge wie bisher")
	_check(captured.position == Vector2(3, 4) and captured.card_feedback_text == "Touchdown" and not is_same(captured.units, s.units) and not is_same(captured.embarked_unit_ids, s.embarked_unit_ids) and not is_same(captured.hex_admission, s.hex_admission), "capture kopiert Arrays/Dicts")
	s.circle_note = "x"
	s.circle_reason = "y"
	s.last_presented = Vector2(7, 7)
	s.clear()
	_check(not s.is_active() and s.units.is_empty() and s.craft_id == "" and s.fireteam_name == "ALL" and s.arrival_mode == "land" and s.approach_angle == "NW" and s.lz_position == Vector2.ZERO and s.circle_note == "" and s.circle_reason == "" and s.hex_admission.is_empty(), "clear wie _clear_drop_sequence_context")
	_check(embarked.is_empty() and is_same(s.embarked_unit_ids, embarked), "clear leert embarked in place")
	_check(s.position == Vector2(3, 4) and s.last_presented == Vector2(7, 7), "clear laesst Position/Anzeige stehen")
	s.reset()
	_check(s.position == Vector2.ZERO and s.last_presented == Vector2.INF and s.parallel_by_craft.is_empty() and not is_same(s.embarked_unit_ids, embarked), "reset")


func _test_parallel() -> void:
	var s = STATE.new()
	var seq := {"craft_id": "gold", "phase": "landed", "units": ["g1"], "embarked_unit_ids": {"g1": true}}
	s.set_parallel("gold", seq)
	_check(s.has_parallel("gold") and is_same(s.get_parallel("gold"), seq) and s.get_parallel("none").is_empty(), "parken ohne Kopie")
	s.set_parallel_field("gold", "units", ["g2"])
	s.add_parallel_embarked("gold", "g2")
	s.remove_parallel_embarked("gold", "g1")
	_check(seq.units == ["g2"] and seq.embarked_unit_ids == {"g2": true}, "Felder einer geparkten Sequenz")
	s.set_parallel("red", {"craft_id": "red"})
	s.remove_parallel_embarked("red", "x")
	_check(not s.get_parallel("red").has("embarked_unit_ids"), "remove ohne embarked-Eintrag wirkungslos")
	s.forget_parallel("gold")
	_check(not s.has_parallel("gold") and s.has_parallel("red"), "forget_parallel")
	var replaced := {"x": {}}
	s.replace_parallel(replaced)
	_check(is_same(s.parallel_by_craft, replaced), "replace_parallel ohne Kopie")

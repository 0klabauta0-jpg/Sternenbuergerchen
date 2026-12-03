extends SceneTree
## MCA-R2a (01.12.2026): Owner-Tests ohne Szene fuer MissionTransportState (Transportbesatzung/Praesenz, Planung).
## Schlusszeile: MCA_R2A_TRANSPORT_STATE passed=N failed=M
const STATE = preload("res://scripts/mission/mission_transport_state.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_test_presence()
	_test_confirmed_ground_transfer()
	_test_confirmed_reboard()
	_test_replace_and_rebuild()
	_test_flags_and_landings()
	_test_team_boarding()
	_test_extraction()
	_test_reset_and_choice()
	print("MCA_R2A_TRANSPORT_STATE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		print("FAIL ", label)


func _test_presence() -> void:
	var s = STATE.new()
	_check(s.embarked_raw() is Dictionary and s.deployed_raw() is Dictionary and s.positions_raw() is Dictionary and s.landings_raw() is Dictionary and s.team_boarding_raw() is Dictionary and s.activation_raw() is Dictionary and s.security_raw() is Dictionary, "Getter nie null")
	s.register_ground("a", Vector2(1, 2))
	s.mark_embarked("a")
	_check(s.is_embarked("a") and not s.is_deployed("a") and not s.positions_raw().has("a"), "Einsteigen verwirft Boden und Position")
	s.mark_deployed("a", Vector2(5, 6))
	_check(not s.is_embarked("a") and s.is_deployed("a") and s.get_position("a") == Vector2(5, 6), "Absetzen mit Position")
	s.mark_embarked("b")
	s.mark_deployed("b")
	_check(s.is_deployed("b") and not s.positions_raw().has("b"), "Absetzen ohne Position setzt keine")
	s.note_embarked("a")
	_check(s.is_embarked("a") and s.is_deployed("a") and s.get_position("a") == Vector2(5, 6), "note_embarked laesst Boden/Position stehen")
	s.forget_embarked("a")
	s.register_ground("c")
	s.embarked_raw()["x"] = true
	_check(s.is_embarked("x") and s.is_deployed("c") and not s.positions_raw().has("c"), "Referenz-Getter: Indexschreiben wirkt im Owner")
	s.set_deployed_position("c", Vector2(9, 9))
	s.forget_deployed("c")
	_check(not s.is_deployed("c") and s.get_position("c") == Vector2(9, 9), "forget_deployed laesst Position")
	s.prune_positions()
	_check(not s.positions_raw().has("c") and s.positions_raw().has("a"), "prune verwirft Positionen ohne Boden")
	s.forget_unit("a")
	_check(not s.is_deployed("a") and not s.positions_raw().has("a") and not s.is_embarked("a"), "forget_unit entfernt alles")
	s.replace_presence({" z ": true, "y": true}, {"q": true}, {"q": Vector2.ONE, "gone": Vector2.ZERO, " ": Vector2.ZERO})
	_check(s.sorted_embarked_ids() == ["y", "z"] and s.serialize_positions() == {"q": Vector2.ONE} and s.embarked_count() == 2, "sortierte ids und serialize_positions")


func _test_confirmed_ground_transfer() -> void:
	var state = STATE.new()
	if not state.has_method("mark_hex_deployed") or not state.has_method("get_ground_transfer"):
		_check(false, "Owner kann bestaetigten Craft-/Admissionbeleg nicht behalten")
		return
	var actor_binding := {"context": 1, "lifecycle": 2, "actor": 3, "root_id": 4}
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "admission", actor_binding)
	actor_binding["actor"] = 99
	var receipt: Dictionary = state.get_ground_transfer("cutlass", "a")
	_check(receipt.get("admission_id") == "admission" and receipt.get("actor_binding", {}).get("actor") == 3, "Absetzbeleg bindet Schiff, Admission und Actor ohne fremde Referenz")
	_check(state.get_ground_transfer("buccaneer", "a").is_empty(), "fremdes Schiff kann bestaetigte Absetzung nicht beanspruchen")
	receipt.clear()
	_check(not state.get_ground_transfer("cutlass", "a").is_empty(), "Leser kann Beleg nicht loeschen")
	state.replace_presence({}, {"a": true})
	_check(not state.get_ground_transfer("cutlass", "a").is_empty(), "identische Anwesenheitsprojektion behaelt den Beleg")
	state.mark_embarked("a")
	state.mark_deployed("a")
	_check(state.get_ground_transfer("cutlass", "a").is_empty(), "Einstieg und spaeterer ungebundener Drop reaktivieren keinen alten Beleg")
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "admission2", actor_binding)
	state.replace_presence({}, {})
	state.register_ground("a")
	_check(state.get_ground_transfer("cutlass", "a").is_empty(), "neue Bodenregistrierung nach Snapshot-Entfernung erzeugt keinen Beleg")
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "admission3", actor_binding)
	state.reset()
	state.register_ground("a")
	_check(state.get_ground_transfer("cutlass", "a").is_empty(), "Reset behaelt keine Livebelege")


func _test_confirmed_reboard() -> void:
	var state = STATE.new()
	if not state.has_method("mark_hex_reboarded") or not state.has_method("get_reboard_transfer"):
		_check(false, "Owner kann den bestaetigten inversen Transfer nicht halten")
		return
	var before := {"context": 1, "lifecycle": 2, "actor": 3, "root_id": 4}
	var after := {"context": 1, "lifecycle": 3, "actor": 3}
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "admission", before)
	var drop: Dictionary = state.get_ground_transfer("cutlass", "a")
	state.mark_hex_reboarded("a", "cutlass", drop, 4, after)
	var reboard: Dictionary = state.get_reboard_transfer("cutlass", "a")
	_check(reboard.get("admission_id") == "admission" and reboard.get("actor_binding") == after, "Reboarding bindet urspruengliche Admission und neuen Lifecycle")
	_check(state.get_ground_transfer("cutlass", "a").is_empty() and state.get_reboard_transfer("other", "a").is_empty(), "Bodenbeleg und fremdes Schiff liefern keinen Reboardbeleg")
	reboard.actor_binding["actor"] = 99
	_check(state.get_reboard_transfer("cutlass", "a").get("actor_binding") == after, "Auslese kann Besitzerbeleg nicht veraendern")
	state.replace_presence({"a": true}, {})
	_check(not state.get_reboard_transfer("cutlass", "a").is_empty(), "identische Anwesenheitsprojektion behaelt den Reboardbeleg")
	state.mark_deployed("a")
	_check(state.get_reboard_transfer("cutlass", "a").is_empty(), "zweite Absetzung beendet den Reboardbeleg")
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "new_admission", before)
	state.mark_hex_reboarded("a", "cutlass", drop, 4, after)
	_check(state.is_embarked("a") and state.get_reboard_transfer("cutlass", "a").is_empty(), "veralteter Ausstiegsbeleg weist Wiedereinstieg nicht nach")
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "new_admission", before)
	state.mark_hex_reboarded("a", "cutlass", state.get_ground_transfer("cutlass", "a"), 4, {"context": 1, "lifecycle": 3, "actor": 9})
	_check(state.get_reboard_transfer("cutlass", "a").is_empty(), "anderer Actor gleicher Unit-ID weist Wiedereinstieg nicht nach")
	state.mark_hex_deployed("a", Vector2.ONE, "cutlass", "new_admission", before)
	state.mark_hex_reboarded("a", "cutlass", state.get_ground_transfer("cutlass", "a"), 4, after)
	state.replace_presence({}, {})
	state.mark_embarked("a")
	_check(state.get_reboard_transfer("cutlass", "a").is_empty(), "Snapshot-Entfernung und ungebundenes Boarding erzeugen keinen Beleg")


func _test_replace_and_rebuild() -> void:
	var s = STATE.new()
	var embarked := {"e": true}
	var positions := {"d": Vector2(3, 3)}
	s.replace_presence(embarked, {"d": true}, positions)
	_check(is_same(s.embarked_raw(), embarked) and is_same(s.positions_raw(), positions), "replace_presence ohne Kopie")
	s.replace_presence(null, {"n": true}, null)
	_check(is_same(s.embarked_raw(), embarked) and s.get_position("d") == Vector2(3, 3) and s.is_deployed("n") and not s.is_deployed("d"), "null-Teile bleiben (Snapshot ersetzt keine Positionen)")
	var active: Array = s.rebuild_embarked_from_payload(["n", "p1", "", " p2 "])
	_check(active == ["p1", "p2"] and s.embarked_raw() == {"p1": true, "p2": true} and not is_same(s.embarked_raw(), embarked), "Kartenwechsel baut embarked ohne Abgesetzte neu")
	_check(STATE.build_unit_state_dict(["a", " ", " b "]) == {"a": true, "b": true}, "build_unit_state_dict")


func _test_flags_and_landings() -> void:
	var s = STATE.new()
	s.mark_fireteam_landed("blue")
	_check(s.has_pending_security("blue") and s.has_pending_activation("blue"), "Absturz/Hex setzt beide Flags")
	s.mark_security_pending("gold")
	_check(s.has_pending_security("gold") and not s.has_pending_activation("gold"), "nur Sicherung (Preview-Zweig)")
	s.mark_activation_pending("gold")
	s.clear_activation("blue")
	s.clear_security("blue")
	_check(not s.has_pending_activation("blue") and not s.has_pending_security("blue") and s.has_pending_activation("gold"), "Flags loeschen")
	var landing := {"ok": true, "resolved_lz_position": Vector2(4, 4)}
	s.set_landing("craft", landing)
	_check(is_same(s.get_landing("craft"), landing) and s.get_landing("other").is_empty(), "Landung je Schiff")
	s.landings_raw().clear()
	_check(s.get_landing("craft").is_empty(), "Landungs-Referenz clear wirkt")
	s.set_landing("craft", landing)
	s.forget_landing("craft")
	_check(s.landings_raw().is_empty(), "forget_landing")


func _test_team_boarding() -> void:
	var s = STATE.new()
	s.begin_team_boarding("blue", "craft")
	_check(s.has_team_boarding("blue") and s.get_team_boarding("blue") == {"craft_id": "craft", "elapsed": 0.0, "poll": 0.0} and not s.is_stable_for_checkpoint(), "Boarding beginnt, Checkpoint instabil")
	var due: Array = s.advance_team_boarding(0.1)
	_check(due.size() == 1 and due[0] == "blue" and is_equal_approx(float(s.get_team_boarding("blue").poll), 0.25), "erste Abfrage sofort faellig, Takt 0,25 s")
	due = s.advance_team_boarding(0.1)
	_check(due.is_empty() and is_equal_approx(float(s.get_team_boarding("blue").elapsed), 0.2), "vor Ablauf des Takts nicht faellig")
	due = s.advance_team_boarding(0.2)
	_check(due.size() == 1 and due[0] == "blue", "nach Takt wieder faellig")
	s.end_team_boarding("blue")
	_check(not s.has_team_boarding("blue") and s.is_stable_for_checkpoint(), "Boarding beendet")


func _test_extraction() -> void:
	var s = STATE.new()
	_check(s.advance_extraction(1.0) == "" and s.extraction_elapsed() == 0.0, "ohne Abholung nichts")
	s.begin_extraction("craft")
	_check(s.extraction_craft_id() == "craft" and not s.is_stable_for_checkpoint(), "Abholung beginnt")
	_check(s.advance_extraction(0.1) == "craft" and is_equal_approx(s.extraction_poll(), 0.25), "erste Abfrage sofort")
	_check(s.advance_extraction(0.1) == "" and is_equal_approx(s.extraction_elapsed(), 0.2), "Takt laeuft")
	_check(s.advance_extraction(0.2) == "craft", "nach Takt faellig")
	s.end_extraction()
	_check(s.extraction_craft_id() == "" and s.is_stable_for_checkpoint(), "Abholung beendet")
	s.set_extraction_craft_id("x")
	s.set_extraction_timing(1.0, 2.0)
	_check(s.extraction_craft_id() == "x" and s.extraction_poll() == 1.0 and s.extraction_elapsed() == 2.0, "Kompatibilitaets-Setter")


func _test_reset_and_choice() -> void:
	var s = STATE.new()
	_check(s.next_drop_choice != null and s.next_drop_choice.stays_aboard("craft"), "Pilotwahl komponiert, Standard an Bord")
	s.next_drop_choice.toggle("craft")
	s.mark_embarked("a")
	s.register_ground("b", Vector2.ONE)
	s.mark_fireteam_landed("blue")
	s.set_landing("craft", {"ok": true})
	s.begin_team_boarding("blue", "craft")
	s.begin_extraction("craft")
	s.reset()
	_check(s.embarked_raw().is_empty() and s.deployed_raw().is_empty() and s.positions_raw().is_empty() and s.activation_raw().is_empty() and s.security_raw().is_empty() and s.landings_raw().is_empty() and s.team_boarding_raw().is_empty() and s.extraction_craft_id() == "" and s.next_drop_choice.stays_aboard("craft"), "reset leert alles inkl. Pilotwahl")

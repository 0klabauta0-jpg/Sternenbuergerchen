extends SceneTree
## MCA-E1/E2/E3 (30.11.2026): schnelle Owner-Tests ohne Szene fuer die drei aus dem Missionscontroller geloesten Zustandsgruppen.
## Schlusszeile: MCA_OWNER_UNITS passed=N failed=M
const LEDGER = preload("res://scripts/mission/polisa_station_service_ledger.gd")
const CHOICE = preload("res://scripts/mission/transport_next_drop_choice.gd")
const RECEIPTS = preload("res://scripts/mission/mission_network_command_receipts.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	_test_choice()
	_test_ledger()
	_test_receipts_dropship()
	_test_receipts_fireteam()
	print("MCA_OWNER_UNITS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		print("FAIL ", label)


func _test_choice() -> void:
	var choice = CHOICE.new()
	_check(choice.stays_aboard("craft") and not choice.disembark_selected("craft"), "E2 Standard: Pilot bleibt an Bord")
	_check(choice.toggle("craft") == false and choice.disembark_selected(" craft ") and not choice.stays_aboard("craft"), "E2 toggle: Pilot steigt aus")
	_check(choice.toggle("craft") == true and choice.stays_aboard("craft"), "E2 toggle zurueck")
	_check(choice.stays_aboard("other"), "E2 zweites Schiff unabhaengig")
	choice.replace_all({"a": false, "b": "no", 3: true, "c": true})
	_check(choice.export_all() == {"a": false, "c": true}, "E2 replace_all filtert String/bool")
	var exported: Dictionary = choice.export_all()
	exported["a"] = true
	_check(choice.disembark_selected("a"), "E2 export_all ist Kopie")
	choice.set_choice("d", false)
	choice.forget("a")
	_check(choice.stays_aboard("a") and choice.disembark_selected("d"), "E2 set_choice/forget")
	choice.reset()
	_check(choice.export_all().is_empty(), "E2 reset")


func _test_ledger() -> void:
	var ledger = LEDGER.new(4711)
	_check(ledger.controller_id() == 4711, "E3 controller_id")
	_check(ledger.lookup_request("craft", "r1", "sig").state == "new", "E3 neuer Request")
	var result := {"ok": true, "craft_id": "x"}
	ledger.store_request("craft", "r1", "sig", result)
	result["ok"] = false
	var replay: Dictionary = ledger.lookup_request("craft", "r1", "sig")
	_check(replay.state == "replay" and replay.result == {"ok": true, "craft_id": "x", "replayed": true}, "E3 Replay als Kopie mit replayed")
	_check(ledger.lookup_request("craft", "r1", "other").state == "conflict", "E3 Signaturkonflikt")
	_check(ledger.lookup_request("handoff", "r1", "sig").state == "new", "E3 Request-Arten getrennt")
	var receipt := {"ok": true, "craft_id": "s", "person_id": "p", "controller_id": 4711}
	ledger.put_receipt("departure", "s", receipt.duplicate(true))
	_check(ledger.has_receipt("departure", "s") and ledger.get_receipt("departure", "s") == receipt and not ledger.has_receipt("retirement", "s"), "E3 Beleg je Art")
	_check(ledger.get_receipt("cancel", "none").is_empty(), "E3 fehlender Beleg ist leer")
	ledger.put_receipt("arrival", "s", {"landing_polisa": {"kind": "landing_polisa"}})
	var arrival: Dictionary = ledger.get_receipt("arrival", "s")
	arrival["disembark_polisa"] = {"kind": "disembark_polisa"}
	ledger.put_receipt("arrival", "s", arrival)
	_check(ledger.get_arrival("s", "disembark_polisa") == {"kind": "disembark_polisa"} and ledger.get_arrival("s", "landing_polisa") == {"kind": "landing_polisa"}, "E3 Ankunft zweistufig")
	ledger.set_pending("cancel", "s", {"source_id": "a"})
	_check(ledger.get_pending("cancel", "s") == {"source_id": "a"} and ledger.get_pending("retirement", "s").is_empty(), "E3 Pending je Art")
	ledger.clear_pending("cancel", "s")
	_check(ledger.get_pending("cancel", "s").is_empty(), "E3 clear_pending")
	ledger.set_pending("home_cleanup", "s", {"person_id": "p"})
	_check(int(Dictionary(ledger.debug_snapshot().pending).home_cleanup.size()) == 1, "E3 debug_snapshot")
	ledger.reset()
	_check(not ledger.has_receipt("departure", "s") and ledger.lookup_request("craft", "r1", "sig").state == "new" and ledger.get_pending("home_cleanup", "s").is_empty() and ledger.controller_id() == 4711, "E3 reset")


func _test_receipts_dropship() -> void:
	var r = RECEIPTS.new()
	var id1: String = r.next_dropship_command_id(7, "blue", "SET_LZ")
	_check(id1 == "dropship:7:1:blue:set_lz" and r.next_dropship_command_id(7, "blue", "call_dropship") == "dropship:7:2:blue:call_dropship", "E1 command_id-Folge")
	r.begin_dropship("blue", id1, "set_lz", {"lz_position": Vector2(10, 20)}, "LZ blue -> HOST")
	_check(r.is_dropship_pending(" blue ") and r.get_pending_count() == 1 and r.get_dropship_pending("blue").phase == "request_sent", "E1 begin pending")
	r.apply_dropship_result({"accepted": true, "craft_id": "blue", "command_type": "set_lz", "command_id": "fremd"})
	_check(r.get_dropship_pending("blue").phase == "request_sent", "E1 fremde command_id aendert nichts")
	r.apply_dropship_result({"accepted": true, "craft_id": "blue", "command_type": "set_lz", "command_id": id1})
	_check(r.get_dropship_pending("blue").phase == "accepted_waiting_snapshot" and r.get_dropship_pending("blue").compact_line == "LZ blue HOST OK", "E1 Hostannahme wartet auf Snapshot")
	_check(not r.apply_dropship_cards([{"craft_id": "blue", "has_lz_position": true, "lz_position": Vector2(99, 99)}]), "E1 nicht passende Karte")
	_check(r.apply_dropship_cards([{"craft_id": "blue", "has_lz_position": true, "lz_position": Vector2(10, 20)}]) and not r.is_dropship_pending("blue"), "E1 Karte erfuellt Pending")
	_check(r.get_dropship_feedback("blue").tone == "success" and r.get_dropship_feedback("blue").compact_line == "LZ blue HOST OK", "E1 Feedback success")
	var step: Dictionary = r.advance(3.5)
	_check(step.expired.is_empty() and step.changed and r.get_dropship_feedback("blue").is_empty(), "E1 Feedback laeuft nach 3 s ab")
	r.begin_dropship("gold", r.next_dropship_command_id(7, "gold", "call_dropship"), "call_dropship", {}, "DROP gold -> HOST")
	step = r.advance(6.0)
	_check(step.expired.is_empty() and not step.changed and r.is_dropship_pending("gold"), "E1 kein Timeout vor 8 s")
	# Wie bisher: die Timeout-Rueckmeldung unterliegt im selben Aufruf dem Feedback-Abbau (2 s < 3 s bleibt sichtbar).
	step = r.advance(2.0)
	_check(step.expired == ["gold"] and not r.is_dropship_pending("gold") and r.get_dropship_feedback("gold").compact_line == "DROPSHIP gold HOST TIMEOUT" and r.get_dropship_feedback("gold").tone == "blocked", "E1 Timeout nach 8 s mit Feedback")
	_check(r.advance(1.0).changed and r.get_dropship_feedback("gold").is_empty(), "E1 Timeout-Feedback laeuft danach ab")
	_check(int(r.debug_snapshot().timeout_count) == 1, "E1 timeout_count")
	r.begin_dropship("red", "dropship:7:9:red:return_dropship", "return_dropship", {}, "RETURN red -> HOST")
	r.apply_dropship_result({"accepted": false, "craft_id": "red", "command_type": "return_dropship", "command_id": ""})
	_check(not r.is_dropship_pending("red"), "E1 blocked result entfernt Pending")
	r.note_blocked_dropship_submit()
	r.set_dropship_feedback(" red ", " RETURN BLOCKIERT ", "BLOCKED")
	_check(int(r.debug_snapshot().blocked_submit_count) == 1 and r.get_dropship_feedback("red") == {"compact_line": "RETURN BLOCKIERT", "tone": "blocked", "remaining_seconds": 3.0, "read_only": true}, "E1 blocked_submit_count und Feedbackform")
	r.clear_dropship_feedback("red")
	_check(r.get_dropship_feedback("red").is_empty(), "E1 clear_dropship_feedback")
	r.replace_dropship_pending({"alpha": {"compact_line": "WAIT HOST"}})
	_check(r.is_dropship_pending("alpha") and r.pending_raw().has("alpha") and int(r.debug_snapshot().pending_count) == 1, "E1 replace_dropship_pending")
	r.replace_dropship_feedback({"beta": {"compact_line": "HOST OK", "tone": "success"}})
	_check(r.feedback_raw().has("beta"), "E1 replace_dropship_feedback")
	_check(r.advance(0.0).changed == false and r.is_dropship_pending("alpha"), "E1 delta 0 aendert nichts")
	_check(RECEIPTS.action_label("set_dropship_arrival_mode") == "ANKUNFT" and RECEIPTS.action_label("x") == "DROPSHIP", "E1 action_label")
	_check(RECEIPTS.card_satisfies_pending({"approach_angle": "se"}, {"command_type": "set_dropship_approach", "payload": {"approach_angle": "SE"}}), "E1 Anflugwinkel-Sanitierung")
	_check(RECEIPTS.card_satisfies_pending({"state": "to_fob"}, {"command_type": "return_dropship"}) and not RECEIPTS.card_satisfies_pending({"state": "waiting"}, {"command_type": "call_dropship"}), "E1 call/return")
	r.reset()
	_check(r.get_pending_count() == 0 and r.next_dropship_command_id(1, "c", "x") == "dropship:1:1:c:x", "E1 reset")


func _test_receipts_fireteam() -> void:
	var r = RECEIPTS.new()
	var id1: String = r.next_fireteam_command_id(5, "blue", "move")
	_check(id1 == "fireteam:5:1:blue:move", "E1 Trupp command_id")
	r.begin_fireteam("blue", {"command_id": id1, "command_type": "move"})
	_check(r.is_fireteam_pending("blue"), "E1 Trupp pending")
	r.advance(60.0)
	# Review 04.12. MP4 (docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md): Truppbefehle laufen jetzt wie Schiffsbefehle ab.
	_check(not r.is_fireteam_pending("blue"), "E1 Trupp laeuft nach der Zeitgrenze ab (MP4)")
	r.begin_fireteam("blue", {"command_id": id1, "command_type": "move"})
	var stale: Dictionary = r.apply_fireteam_result({"accepted": true, "fireteam_id": "blue", "command_id": "fremd", "command_type": "move"})
	_check(r.is_fireteam_pending("blue") and stale.compact_line == "MOVE BLUE HOST OK", "E1 fremde Trupp-Quittung loest nicht")
	var feedback: Dictionary = r.apply_fireteam_result({"accepted": false, "fireteam_id": "BLUE", "command_id": id1, "reason": "peer_team_mismatch"})
	_check(not r.is_fireteam_pending("blue") and feedback.status == "blocked" and feedback.compact_line == "MOVE BLUE BLOCKIERT | FALSCHES TEAM", "E1 Trupp blockiert mit Standardtyp aus Pending")
	var copy: Dictionary = r.fireteam_feedback()
	copy["status"] = "x"
	_check(r.fireteam_feedback().status == "blocked", "E1 fireteam_feedback ist Kopie")

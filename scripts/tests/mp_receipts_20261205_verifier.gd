extends SceneTree
## Review 04.12., Mehrspieler: C1 (Folgeflugwinkel im Snapshot und in der Quittung), MP4 (Truppbefehl ohne Zeitgrenze),
## MP8 (Rueckkehr nur bei to_fob/to_homebase bestaetigt). Task: docs/tasks/MEHRSPIELER_MP_C1_2026_12_05.md
const CONTRACT = preload("res://scripts/multiplayer/multiplayer_snapshot_contract.gd")
const RECEIPTS = preload("res://scripts/mission/mission_network_command_receipts.gd")
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	var contract = CONTRACT.new()
	# C1: Host speichert den geflogenen Winkel NW und die Wahl SE fuer den naechsten Flug.
	var cards: Array = contract.call("_normalize_mission_drop_cards", [{"craft_id":"ship_a", "state":"landed", "approach_angle":"nw", "next_approach_angle":"se"}])
	var card: Dictionary = cards[0] if not cards.is_empty() else {}
	check(String(card.get("next_approach_angle", "")) == "SE", "C1 Snapshot-Vertrag reicht next_approach_angle durch")
	check(String(card.get("approach_angle", "")) == "NW", "C1 geflogener Winkel bleibt erhalten")
	var bad: Array = contract.call("_normalize_mission_drop_cards", [{"craft_id":"ship_a", "approach_angle":"NW", "next_approach_angle":"XX"}])
	check(not Dictionary(bad[0]).has("next_approach_angle"), "C1 unbekannter Folgewinkel wird verworfen")
	var none: Array = contract.call("_normalize_mission_drop_cards", [{"craft_id":"ship_a", "approach_angle":"NW"}])
	check(not Dictionary(none[0]).has("next_approach_angle"), "C1 ohne Absetzfolge kein Folgewinkel")
	var pending_se := {"command_type":"set_dropship_approach", "payload":{"approach_angle":"SE"}}
	check(RECEIPTS.card_satisfies_pending(card, pending_se), "C1 Quittung erkennt die Wahl SE im Folgewinkel")
	check(not RECEIPTS.card_satisfies_pending(card, {"command_type":"set_dropship_approach", "payload":{"approach_angle":"NW"}}), "C1 geflogener Winkel quittiert keine Wahl, die der Host als Folgewinkel SE haelt")
	check(RECEIPTS.card_satisfies_pending(none[0], {"command_type":"set_dropship_approach", "payload":{"approach_angle":"NW"}}), "C1 ohne Folge vergleicht weiter approach_angle")
	var receipts = RECEIPTS.new()
	receipts.begin_dropship("ship_a", "c1", "set_dropship_approach", {"approach_angle":"SE"}, "APPROACH SHIP_A SE")
	receipts.apply_dropship_cards(cards)
	check(not receipts.is_dropship_pending("ship_a"), "C1 ausstehender Anflugbefehl wird durch den Snapshot quittiert")

	# MP4: Truppbefehl ohne Antwort laeuft nach der Zeitgrenze ab.
	var r4 = RECEIPTS.new()
	r4.begin_fireteam("alpha", {"command_id":"fireteam:2:1:alpha:move", "command_type":"move"})
	r4.advance(1.0)
	check(r4.is_fireteam_pending("alpha"), "MP4 Truppbefehl bleibt vor der Zeitgrenze ausstehend")
	var advanced: Dictionary = r4.advance(RECEIPTS.PENDING_TIMEOUT_SECONDS)
	check(not r4.is_fireteam_pending("alpha"), "MP4 Truppbefehl laeuft nach der Zeitgrenze ab")
	check(bool(advanced.get("changed", false)), "MP4 Ablauf meldet eine Aenderung fuer die Anzeige")
	check(Array(advanced.get("expired", [])).is_empty(), "MP4 Trupp erscheint nicht in der Schiffsliste der Ablaeufe")
	check(String(r4.fireteam_feedback().get("compact_line", "")).contains("TIMEOUT"), "MP4 Rueckmeldung nennt den Ablauf")
	r4.begin_fireteam("bravo", {"command_id":"x", "command_type":"move"})
	r4.advance(5.0)
	r4.apply_fireteam_result({"fireteam_id":"bravo", "command_id":"x", "accepted":true})
	r4.begin_fireteam("bravo", {"command_id":"y", "command_type":"move"})
	r4.advance(5.0)
	check(r4.is_fireteam_pending("bravo"), "MP4 neuer Befehl startet mit voller Zeitgrenze")

	# MP8: Rueckkehr gilt nur auf dem Rueckweg als bestaetigt.
	var ret := {"command_type":"return_dropship", "payload":{}}
	check(not RECEIPTS.card_satisfies_pending({"state":"to_mission"}, ret), "MP8 Anflug zum Einsatz bestaetigt keine Rueckkehr")
	check(RECEIPTS.card_satisfies_pending({"state":"to_fob"}, ret), "MP8 to_fob bestaetigt die Rueckkehr")
	check(RECEIPTS.card_satisfies_pending({"state":"TO_HOMEBASE"}, ret), "MP8 to_homebase bestaetigt die Rueckkehr")
	# Ein gelandetes Schiff startet die Rueckkehr im Zustand outbound (Abflug vom Landeplatz).
	check(RECEIPTS.card_satisfies_pending({"state":"outbound"}, ret), "Rueckkehr vom Landeplatz (outbound) wird bestaetigt")
	check(not RECEIPTS.card_satisfies_pending({"state":"landed"}, ret), "gelandetes Schiff bestaetigt keine Rueckkehr")

	print("=== MP_RECEIPTS_20261205: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

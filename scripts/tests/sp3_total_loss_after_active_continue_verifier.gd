extends "res://scripts/tests/campaign_total_loss_penalty_verifier.gd"
## SP3 (Code-Review 04.12.): Totalverlust, Spiel in der Nachbesprechung geschlossen, "Fortsetzen" stellt den Einsatzstand her.
## Dann wendet _ready den Malus nicht an (active_restore_in_progress). Nach der Heimkehr lehnte jedes Heimspeichern mit
## pending_total_loss_unapplied ab. Erwartet: das erste Heimspeichern holt den Malus genau einmal nach, speichert und raeumt
## die Zusatzdatei weg; weitere Speichern und Neuladen ziehen nichts mehr ab.
## Nachbau ohne echten Einsatz: Sitzung "continue", die Zusatzdatei passt zum Basisstand, in dieser Sitzung nicht gestaget,
## und der Start kam ueber einen Einsatzstand (active_pending gesetzt, Wiederherstellen abgeschlossen).

func _run() -> void:
	_configure_entry()
	await _sp3()
	print("SP3_TOTAL_LOSS_AFTER_ACTIVE_CONTINUE passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

func _sp3() -> void:
	if not await _open_scene("campaign", "new"): return
	_set_credits(2000)
	if not _save_base("SP3 Start"): return
	await _close()
	if not await _open_scene("campaign", "continue"): return
	_check(_credits() == 2000 and not _pending_exists(), "SP3: Ausgangsstand 2000 Credits, keine Zusatzdatei")
	var staged: Dictionary = _flow.call("_stage_total_loss_penalty", _loss_result())
	_check(int(staged.get("rescue_fee", -1)) == 500 and _pending_exists(), "SP3: Malus 500 liegt in der Zusatzdatei")
	# Nachbau der neuen Sitzung nach "Fortsetzen" mit Einsatzstand: nichts gestaget, Einsatzstand war da, Wiederherstellen fertig.
	_flow.set("_pending_total_loss_staged_sha256", "")
	_flow.get("_campaign_start").set("active_pending", {"sp3_restored": true})
	var saved: Dictionary = _flow.call("request_campaign_save")
	_check(bool(saved.get("ok", false)), "SP3: Heimspeichern nach der Heimkehr gelingt (%s)" % saved.get("reason", ""))
	_check(_credits() == 1500, "SP3: Malus nachgeholt, 2000 -> 1500 (%d)" % _credits())
	_check(String(_roster_unit(LEADER).get("availability_status", "")) == "wounded", "SP3: Anfuehrer leicht verwundet")
	_check(_disk_credits() == 1500, "SP3: Malus mit dem Basisstand gespeichert (%d)" % _disk_credits())
	_check(not _pending_exists(), "SP3: Zusatzdatei nach dem Speichern entfernt")
	_check(_flow.get("_total_loss_penalty_unsaved") == false, "SP3: kein ungespeicherter Malus mehr")
	var again: Dictionary = _flow.call("request_campaign_save")
	_check(bool(again.get("ok", false)) and _credits() == 1500, "SP3: zweites Speichern ok, kein zweiter Abzug (%d, %s)" % [_credits(), again.get("reason", "")])
	await _close()
	if not await _open_scene("campaign", "continue"): return
	_check(_credits() == 1500 and not _pending_exists(), "SP3: nach Neuladen weiter 1500, nichts ausstehend (%d)" % _credits())
	var third: Dictionary = _flow.call("request_campaign_save")
	_check(bool(third.get("ok", false)), "SP3: Speichern nach Neuladen gelingt (%s)" % third.get("reason", ""))
	await _close()

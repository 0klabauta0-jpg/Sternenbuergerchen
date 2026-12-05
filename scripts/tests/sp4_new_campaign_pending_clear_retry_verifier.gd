extends "res://scripts/tests/campaign_total_loss_penalty_verifier.gd"
## SP4 (Code-Review 04.12.): Scheitert beim Start einer neuen Kampagne das Loeschen der alten Malus-Zusatzdatei einmal,
## setzte _apply_pending_total_loss_penalty _pending_new_campaign_clear_failed und jedes Heimspeichern lieferte pending_changed.
## Erwartet: das Heimspeichern versucht das Loeschen erneut; gelingt es (oder fehlt die Datei schon), wird der Merker
## zurueckgesetzt und gespeichert. Ein eigener, in dieser Sitzung gestageter Malus bleibt dabei erhalten.
## Haelt noch jemand die Schreibsperre, bleibt das Speichern gesperrt, bis sie frei ist.

const WRITER := preload("res://scripts/core/atomic_file_writer.gd")
const SAVE_LOCK_SCRIPT := preload("res://scripts/core/save_lock.gd")

func _run() -> void:
	_configure_entry()
	await _sp4()
	print("SP4_NEW_CAMPAIGN_PENDING_CLEAR_RETRY passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

func _write_old_pending() -> bool:
	if _pending_exists(): DirAccess.remove_absolute(ProjectSettings.globalize_path(STORE.PENDING_TOTAL_LOSS_PATH))
	var written: Dictionary = STORE.save_pending_total_loss({"loss_id": "sp4_old", "job_id": "old", "penalty": {"rescue_fee": 400}})
	return _check(bool(written.get("ok", false)) and _pending_exists(), "SP4: alte Zusatzdatei liegt vor (%s)" % written.get("reason", ""))

func _sp4() -> void:
	if not await _open_scene("campaign", "new"): return
	_set_credits(2000)
	if not _save_base("SP4 Start"): return
	# A: Loeschen beim Start ist gescheitert, die alte Datei liegt noch.
	if not _write_old_pending(): return
	_flow.set("_pending_new_campaign_clear_failed", true)
	var saved: Dictionary = _flow.call("request_campaign_save")
	_check(bool(saved.get("ok", false)), "SP4 A: Heimspeichern gelingt nach erneutem Loeschen (%s)" % saved.get("reason", ""))
	_check(not _pending_exists(), "SP4 A: alte Zusatzdatei entfernt")
	_check(_flow.get("_pending_new_campaign_clear_failed") == false, "SP4 A: Merker zurueckgesetzt")
	_check(_credits() == 2000, "SP4 A: kein Malus aus der alten Datei (%d)" % _credits())
	# B: Datei fehlt inzwischen schon.
	_flow.set("_pending_new_campaign_clear_failed", true)
	var missing: Dictionary = _flow.call("request_campaign_save")
	_check(bool(missing.get("ok", false)) and _flow.get("_pending_new_campaign_clear_failed") == false, "SP4 B: Datei fehlt schon: Speichern ok, Merker zurueck (%s)" % missing.get("reason", ""))
	# C: Schreibsperre gehalten: bleibt gesperrt; nach Freigabe gelingt es.
	if not _write_old_pending(): return
	_flow.set("_pending_new_campaign_clear_failed", true)
	var lock_path: String = WRITER.lock_path_for(STORE.PENDING_TOTAL_LOSS_PATH)
	var lease: Dictionary = SAVE_LOCK_SCRIPT.acquire(lock_path)
	if _check(bool(lease.get("ok", false)) and WRITER.is_write_locked(STORE.PENDING_TOTAL_LOSS_PATH), "SP4 C: Schreibsperre der Zusatzdatei gehalten"):
		var blocked: Dictionary = _flow.call("request_campaign_save")
		_check(not bool(blocked.get("ok", false)) and _pending_exists() and _flow.get("_pending_new_campaign_clear_failed") == true, "SP4 C: mit gehaltener Sperre weiter gesperrt (%s)" % blocked.get("reason", ""))
		SAVE_LOCK_SCRIPT.release(lock_path)
	var freed: Dictionary = _flow.call("request_campaign_save")
	_check(bool(freed.get("ok", false)) and not _pending_exists() and _flow.get("_pending_new_campaign_clear_failed") == false, "SP4 C: nach Freigabe gelingt es (%s)" % freed.get("reason", ""))
	# D: eigener neuer Malus dieser Sitzung bleibt erhalten.
	_flow.set("_pending_new_campaign_clear_failed", true)
	var staged: Dictionary = _flow.call("_stage_total_loss_penalty", _loss_result())
	var own_sha: String = FileAccess.get_sha256(STORE.PENDING_TOTAL_LOSS_PATH) if _pending_exists() else ""
	_check(int(staged.get("rescue_fee", -1)) == 500 and not own_sha.is_empty(), "SP4 D: eigener Malus gestaget")
	_flow.call("request_campaign_save")
	_check(_pending_exists() and FileAccess.get_sha256(STORE.PENDING_TOTAL_LOSS_PATH) == own_sha, "SP4 D: eigene Zusatzdatei bleibt unveraendert")
	_check(_flow.get("_pending_new_campaign_clear_failed") == false, "SP4 D: Merker zurueckgesetzt")
	await _close()

extends SceneTree
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const CONFIG = preload("res://scripts/meta/campaign_start_configuration.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
class Flow extends Node:
	var _total_loss_penalty_unsaved := false
	var _pending_total_loss_applied_sha256 := ""
	var _pending_total_loss_staged_sha256 := ""

func _init() -> void: call_deferred("_run")

func _run() -> void:
	if not GUARD.verdict_from_environment().ok: quit(2); return
	var loaded: Dictionary = HOME.load_checkpoint()
	if not loaded.get("ok",false): print("REVIEW_PENDING_GUARD fixture unavailable ", loaded); quit(2); return
	var payload: Dictionary = loaded.payload
	var before := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var original_bytes := FileAccess.get_file_as_bytes(HOME.DEFAULT_PATH)
	var stale_config = CONFIG.new()
	var other := payload.duplicate(true)
	other.supply.credits = int(other.supply.credits) - 2
	var external_save: Dictionary = HOME.save_checkpoint(other)
	var other_hash := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var stale_flow := Flow.new()
	root.add_child(stale_flow)
	var stale_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH])
	var stale_write: Dictionary = stale_config._commit_home_checkpoint_locked(stale_flow, payload.duplicate(true), false, "") if stale_lease.get("ok",false) else {}
	var stale_ok: bool = external_save.get("ok",false) and stale_write.get("reason") == "checkpoint_changed" and FileAccess.get_sha256(HOME.DEFAULT_PATH) == other_hash
	LOCK.release(stale_lease)
	stale_flow.free()
	var restore := FileAccess.open(HOME.DEFAULT_PATH, FileAccess.WRITE)
	restore.store_buffer(original_bytes)
	restore.close()
	var pending: Dictionary = HOME.save_pending_total_loss({"loss_id":"review_loss", "penalty":{}}, HOME.PENDING_TOTAL_LOSS_PATH, HOME.DEFAULT_PATH, before)
	var pending_hash := FileAccess.get_sha256(HOME.PENDING_TOTAL_LOSS_PATH)
	var direct: Dictionary = HOME.save_checkpoint(payload)
	var flow := Flow.new()
	root.add_child(flow)
	var config = CONFIG.new()
	var lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH])
	var blocked: Dictionary = config._commit_home_checkpoint_locked(flow, payload.duplicate(true), false, "") if lease.get("ok",false) else {}
	var ok: bool = stale_ok and pending.get("ok",false) and not direct.get("ok",false) and blocked.get("reason") == "pending_total_loss_unapplied" and FileAccess.get_sha256(HOME.DEFAULT_PATH) == before and FileAccess.get_sha256(HOME.PENDING_TOTAL_LOSS_PATH) == pending_hash
	flow._total_loss_penalty_unsaved = true
	flow._pending_total_loss_applied_sha256 = pending_hash
	var changed := payload.duplicate(true)
	changed.supply.credits = int(changed.supply.credits) - 1
	var committed: Dictionary = config._commit_home_checkpoint_locked(flow, changed, false, "") if lease.get("ok",false) else {}
	ok = ok and committed.get("ok",false) and FileAccess.get_sha256(HOME.DEFAULT_PATH) != before and not HOME.load_pending_total_loss().get("matches_checkpoint",true)
	ok = LOCK.release(lease) and ok
	var replacement := FileAccess.open(HOME.PENDING_TOTAL_LOSS_PATH, FileAccess.WRITE)
	replacement.store_string("newer sidecar")
	replacement.close()
	var newer_hash := FileAccess.get_sha256(HOME.PENDING_TOTAL_LOSS_PATH)
	var stale_clear: Dictionary = HOME.clear_pending_total_loss(HOME.PENDING_TOTAL_LOSS_PATH, pending_hash)
	ok = ok and stale_clear.get("reason") == "pending_changed" and FileAccess.get_sha256(HOME.PENDING_TOTAL_LOSS_PATH) == newer_hash
	var cleared: Dictionary = HOME.clear_pending_total_loss(HOME.PENDING_TOTAL_LOSS_PATH, newer_hash)
	ok = ok and cleared.get("ok",false)
	var invalid := FileAccess.open(HOME.DEFAULT_PATH, FileAccess.WRITE)
	invalid.store_string("not valid json")
	invalid.close()
	var invalid_hash := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var rejected: Dictionary = HOME.save_checkpoint(payload)
	ok = ok and not rejected.get("ok",false) and FileAccess.get_sha256(HOME.DEFAULT_PATH) == invalid_hash
	flow.free()
	print("REVIEW_PENDING_GUARD ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

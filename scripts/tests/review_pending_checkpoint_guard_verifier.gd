extends SceneTree
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const CONFIG = preload("res://scripts/meta/campaign_start_configuration.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
class Flow extends Node:
	var _total_loss_penalty_unsaved := false
	var _pending_total_loss_applied_sha256 := ""
	var _pending_total_loss_staged_sha256 := ""
	var _pending_new_campaign_clear_failed := false

func _init() -> void: call_deferred("_run")
func _active_valid(value: Dictionary) -> Dictionary: return {"ok":value.get("schema") == "checkpoint_lock_test"}

func _run() -> void:
	if not GUARD.verdict_from_environment().ok: quit(2); return
	var loaded: Dictionary = HOME.load_checkpoint()
	if not loaded.get("ok",false): print("REVIEW_PENDING_GUARD fixture unavailable ", loaded); quit(2); return
	var payload: Dictionary = loaded.payload
	var before := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var entry_flow := Flow.new()
	root.add_child(entry_flow)
	var entry_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH])
	var entry_config = CONFIG.new()
	entry_config.configure(entry_flow, {"action":"continue_home"})
	var entry_ok: bool = not entry_config.error_message.is_empty() and FileAccess.get_sha256(HOME.DEFAULT_PATH) == before
	LOCK.release(entry_lease)
	entry_flow.free()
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
	var stale_new_clear: Dictionary = HOME.clear_pending_total_loss(HOME.PENDING_TOTAL_LOSS_PATH, "", "missing")
	var direct: Dictionary = HOME.save_checkpoint(payload)
	var flow := Flow.new()
	root.add_child(flow)
	var config = CONFIG.new()
	var lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH])
	var blocked: Dictionary = config._commit_home_checkpoint_locked(flow, payload.duplicate(true), false, "") if lease.get("ok",false) else {}
	var ok: bool = entry_ok and stale_ok and pending.get("ok",false) and stale_new_clear.get("reason") == "pending_changed" and not direct.get("ok",false) and blocked.get("reason") == "pending_total_loss_unapplied" and FileAccess.get_sha256(HOME.DEFAULT_PATH) == before and FileAccess.get_sha256(HOME.PENDING_TOTAL_LOSS_PATH) == pending_hash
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
	flow._total_loss_penalty_unsaved = false
	var new_config = CONFIG.new()
	new_config._retire_active_on_home_save = true
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://scripts/tests/review_checkpoint_new_active_child.gd"]))
	var deadline := Time.get_ticks_msec() + 20000
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	var child_done := pid > 0 and not OS.is_process_running(pid) and FileAccess.file_exists("user://campaigns/introduction/review_new_active_done")
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid)
	var active_hash := FileAccess.get_sha256(ACTIVE.DEFAULT_PATH)
	var stale_active: Dictionary = ACTIVE.save_checkpoint({"schema":"checkpoint_lock_test", "revision":2}, _active_valid, ACTIVE.DEFAULT_PATH, _active_valid, new_config._active_checkpoint_version)
	var before_new_home := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var new_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH])
	var stale_new: Dictionary = new_config._commit_home_checkpoint_locked(flow, changed, false, "") if new_lease.get("ok",false) else {}
	ok = ok and child_done and stale_active.get("reason") == "active_checkpoint_changed" and stale_new.get("reason") == "active_checkpoint_changed" and FileAccess.get_sha256(ACTIVE.DEFAULT_PATH) == active_hash and FileAccess.get_sha256(HOME.DEFAULT_PATH) == before_new_home
	LOCK.release(new_lease)
	var invalid := FileAccess.open(HOME.DEFAULT_PATH, FileAccess.WRITE)
	invalid.store_string("not valid json")
	invalid.close()
	var invalid_hash := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var rejected: Dictionary = HOME.save_checkpoint(payload)
	ok = ok and not rejected.get("ok",false) and FileAccess.get_sha256(HOME.DEFAULT_PATH) == invalid_hash
	print("REVIEW_PENDING_GUARD ", "PASS" if ok else "FAIL")
	var sp1 := {"passed":0, "failed":0}
	_check_sp1_replace_invalid_home(flow, payload, invalid_hash, "", sp1)
	# Anlassfall: gueltiges JSON, aber nach einem Formatwechsel ungueltiges Schema (Pflichtfeld craft fehlt).
	var schema_invalid := payload.duplicate(true)
	schema_invalid.erase("craft")
	var schema_file := FileAccess.open(HOME.DEFAULT_PATH, FileAccess.WRITE)
	schema_file.store_string(JSON.stringify(schema_invalid, "\t", true))
	schema_file.close()
	_check(HOME.load_checkpoint().get("reason") == "invalid_checkpoint", "sp1_schema_fixture_is_schema_invalid", HOME.load_checkpoint().get("reason"), sp1)
	_check_sp1_replace_invalid_home(flow, payload, FileAccess.get_sha256(HOME.DEFAULT_PATH), "_schema", sp1)
	await _check_sp1_locked_home_kept(flow, sp1)
	flow.free()
	print("=== RESULTS: %d passed, %d failed ===" % [sp1.passed + int(ok), sp1.failed + int(not ok)])
	quit(0 if ok and sp1.failed == 0 else 1)

func _check(passed: bool, name: String, detail: Variant, counts: Dictionary) -> void:
	print(("PASS: " if passed else "FAIL: ") + name + ("" if passed else " " + str(detail)))
	counts.passed += int(passed)
	counts.failed += int(not passed)

## SP1 (Task SP1_KAMPAGNE_ERSETZEN_2026_12_04): Der bestaetigte Weg "neue Kampagne ersetzt vorhandenen Stand"
## legt einen ungueltigen Basisstand weg und schreibt danach; ein normaler Heimspeicher bleibt abgelehnt.
func _check_sp1_replace_invalid_home(flow: Node, payload: Dictionary, invalid_hash: String, label: String, counts: Dictionary) -> void:
	var invalid_bytes := FileAccess.get_file_as_bytes(HOME.DEFAULT_PATH)
	var archive := HOME.DEFAULT_PATH.trim_suffix(".json") + ".retired-" + invalid_hash + ".json"
	# Gegenfall: normaler Heimspeicher ueber dem ungueltigen Vorgaenger (Owner-Pfad mit beobachteter Version).
	var home_config = CONFIG.new()
	home_config._home_checkpoint_version = ATOMIC.file_version(HOME.DEFAULT_PATH)
	var home_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH])
	var home_write: Dictionary = home_config._commit_home_checkpoint_locked(flow, payload.duplicate(true), false, "") if home_lease.get("ok",false) else {}
	LOCK.release(home_lease)
	_check(home_write.get("reason") == "previous_checkpoint_invalid" and FileAccess.get_sha256(HOME.DEFAULT_PATH) == invalid_hash and not FileAccess.file_exists(archive), "sp1_home_save_over_invalid_rejected" + label, home_write, counts)
	# Weglegen scheitert (abweichendes Archiv liegt schon da): Start lehnt ab, beide Dateien bleiben bytegleich.
	var blocker := FileAccess.open(archive, FileAccess.WRITE)
	blocker.store_string("different archive")
	blocker.close()
	var blocker_hash := FileAccess.get_sha256(archive)
	var failed_config = CONFIG.new()
	var failed_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH, HOME.PENDING_TOTAL_LOSS_PATH])
	var failed_start: Dictionary = failed_config._prepare_checkpoint_entry_locked(flow, "new") if failed_lease.get("ok",false) else {}
	LOCK.release(failed_lease)
	_check(not failed_start.get("ok",true) and not String(failed_start.get("message","")).is_empty() and FileAccess.get_sha256(HOME.DEFAULT_PATH) == invalid_hash and FileAccess.get_sha256(archive) == blocker_hash, "sp1_retire_failure_rejects_start_and_keeps_files" + label, failed_start, counts)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive))
	# Bestaetigter Ersatz: Start legt die Altdatei weg, der Startstand wird geschrieben und laedt wieder.
	var new_config = CONFIG.new()
	var new_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH, HOME.PENDING_TOTAL_LOSS_PATH])
	var started: Dictionary = new_config._prepare_checkpoint_entry_locked(flow, "new") if new_lease.get("ok",false) else {}
	_check(started.get("ok",false) and not FileAccess.file_exists(HOME.DEFAULT_PATH) and FileAccess.file_exists(archive) and FileAccess.get_file_as_bytes(archive) == invalid_bytes, "sp1_replace_start_retires_invalid_home" + label, {"start":started, "home_exists":FileAccess.file_exists(HOME.DEFAULT_PATH), "archive_exists":FileAccess.file_exists(archive)}, counts)
	var written: Dictionary = new_config._commit_home_checkpoint_locked(flow, payload.duplicate(true), false, "") if new_lease.get("ok",false) else {}
	LOCK.release(new_lease)
	_check(written.get("ok",false), "sp1_replace_writes_start_checkpoint" + label, written, counts)
	var reloaded: Dictionary = HOME.load_checkpoint()
	_check(reloaded.get("ok",false) and FileAccess.get_file_as_bytes(archive) == invalid_bytes, "sp1_replaced_checkpoint_reloads_and_archive_kept" + label, reloaded.get("reason",""), counts)
	# Gueltiger alter Stand: "neu" legt nichts weg (bisheriges Verhalten).
	var valid_hash := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var valid_archive := HOME.DEFAULT_PATH.trim_suffix(".json") + ".retired-" + valid_hash + ".json"
	var valid_config = CONFIG.new()
	var valid_lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH, HOME.PENDING_TOTAL_LOSS_PATH])
	var valid_start: Dictionary = valid_config._prepare_checkpoint_entry_locked(flow, "new") if valid_lease.get("ok",false) else {}
	LOCK.release(valid_lease)
	_check(valid_start.get("ok",false) and FileAccess.get_sha256(HOME.DEFAULT_PATH) == valid_hash and not FileAccess.file_exists(valid_archive), "sp1_valid_home_not_retired_on_new" + label, valid_start, counts)

## SP1: Ein gueltiger, aber gerade nicht lesbarer Basisstand (exklusiv gesperrt) wird beim Ersetzen nicht weggelegt.
func _check_sp1_locked_home_kept(flow: Node, counts: Dictionary) -> void:
	var valid_hash := FileAccess.get_sha256(HOME.DEFAULT_PATH)
	var archive := HOME.DEFAULT_PATH.trim_suffix(".json") + ".retired-" + valid_hash + ".json"
	var ready := ProjectSettings.globalize_path("user://campaigns/sp1_lock_ready")
	var release := ProjectSettings.globalize_path("user://campaigns/sp1_lock_release")
	var hold := "$s=[System.IO.File]::Open('%s','Open','Read','None'); try { [System.IO.File]::WriteAllText('%s','ready'); $d=[DateTime]::UtcNow.AddSeconds(30); while (-not [System.IO.File]::Exists('%s') -and [DateTime]::UtcNow -lt $d) { Start-Sleep -Milliseconds 50 } } finally { $s.Dispose() }" % [ProjectSettings.globalize_path(HOME.DEFAULT_PATH), ready, release]
	var pid := OS.create_process("powershell.exe", PackedStringArray(["-NoProfile", "-WindowStyle", "Hidden", "-Command", hold]))
	var deadline := Time.get_ticks_msec() + 25000
	while pid > 0 and OS.is_process_running(pid) and not FileAccess.file_exists(ready) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	var locked := FileAccess.file_exists(ready) and FileAccess.open(HOME.DEFAULT_PATH, FileAccess.READ) == null
	var lease: Dictionary = LOCK.acquire([HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH, HOME.PENDING_TOTAL_LOSS_PATH])
	var direct: Dictionary = HOME._retire_invalid_checkpoint_locked(valid_hash, HOME.DEFAULT_PATH) if lease.get("ok",false) and locked else {}
	var started: Dictionary = CONFIG.new()._prepare_checkpoint_entry_locked(flow, "new") if lease.get("ok",false) and locked else {}
	LOCK.release(lease)
	var signal_file := FileAccess.open(release, FileAccess.WRITE)
	signal_file.store_string("release")
	signal_file.close()
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(.05).timeout
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid)
	_check(locked and not direct.get("ok",true) and not started.get("ok",true) and FileAccess.get_sha256(HOME.DEFAULT_PATH) == valid_hash and not FileAccess.file_exists(archive), "sp1_unreadable_valid_home_not_retired", {"locked":locked, "direct":direct, "start":started}, counts)

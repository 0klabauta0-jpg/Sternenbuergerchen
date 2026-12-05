extends SceneTree

const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const SAVE_LOCK = preload("res://scripts/core/save_lock.gd")
const DIRECTORY = "user://campaigns/review_transaction_lock"
const ACTIVE_PATH = DIRECTORY + "/active.json"
const HOME_PATH = DIRECTORY + "/home.json"
const PENDING_PATH = DIRECTORY + "/pending.json"

func _init() -> void:
	call_deferred("_run")

func _valid(value: Dictionary) -> Dictionary:
	return {"ok": value.get("schema") == "checkpoint_lock_test"}

func _old(value: Dictionary) -> Dictionary:
	return {"ok": value.get("schema") == "checkpoint_lock_test" and value.get("revision") == 1}

func _new(value: Dictionary) -> Dictionary:
	return {"ok": value.get("schema") == "checkpoint_lock_test" and value.get("revision") == 2}

func _prior_home_changed(_value: Dictionary) -> Dictionary:
	return {"ok":false, "reason":"active_home_mismatch"}

func _run() -> void:
	if not GUARD.verdict_from_environment().ok:
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var old := {"schema":"checkpoint_lock_test", "revision":1}
	var newer := {"schema":"checkpoint_lock_test", "revision":2}
	var ok: bool = ACTIVE.save_checkpoint(old, _valid, ACTIVE_PATH).get("ok", false)
	var before := FileAccess.get_sha256(ACTIVE_PATH)
	var home := FileAccess.open(HOME_PATH, FileAccess.WRITE)
	home.store_string("home fixture")
	home.close()
	var lock := ProjectSettings.globalize_path(DIRECTORY.path_join(".campaign-checkpoint.lock"))
	ok = ok and DirAccess.make_dir_absolute(lock) == OK
	var save: Dictionary = ACTIVE.save_checkpoint(newer, _valid, ACTIVE_PATH)
	var archive: Dictionary = ACTIVE.archive_checkpoint(before, ACTIVE_PATH)
	var pending: Dictionary = HOME.save_pending_total_loss({"loss_id":"loss", "penalty":{}}, PENDING_PATH, HOME_PATH)
	ok = ok and not save.get("ok", false) and not archive.get("ok", false) and not pending.get("ok", false)
	ok = ok and FileAccess.get_sha256(ACTIVE_PATH) == before and not FileAccess.file_exists(PENDING_PATH)
	DirAccess.remove_absolute(lock)
	var archive_path := ACTIVE_PATH.trim_suffix(".json") + ".retired-" + before + ".json"
	var archived := FileAccess.open(archive_path, FileAccess.WRITE)
	archived.store_buffer(FileAccess.get_file_as_bytes(ACTIVE_PATH))
	archived.close()
	var retry: Dictionary = ACTIVE.archive_checkpoint(before, ACTIVE_PATH)
	ok = ok and retry.get("ok", false) and not FileAccess.file_exists(ACTIVE_PATH) and FileAccess.get_sha256(archive_path) == before
	var invalid := FileAccess.open(ACTIVE_PATH, FileAccess.WRITE)
	invalid.store_string("not valid json")
	invalid.close()
	var invalid_hash := FileAccess.get_sha256(ACTIVE_PATH)
	var invalid_save: Dictionary = ACTIVE.save_checkpoint(newer, _valid, ACTIVE_PATH)
	ok = ok and not invalid_save.get("ok", false) and FileAccess.get_sha256(ACTIVE_PATH) == invalid_hash
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ACTIVE_PATH))
	ok = ok and ACTIVE.save_checkpoint(old, _old, ACTIVE_PATH).get("ok",false)
	ok = ok and ACTIVE.save_checkpoint(newer, _new, ACTIVE_PATH, _old).get("ok",false)
	var stable_hash := FileAccess.get_sha256(ACTIVE_PATH)
	var calls := [0]
	var changed_at_lock := func(_value: Dictionary) -> Dictionary:
		calls[0] += 1
		return {"ok": calls[0] < 3, "reason":"checkpoint_changed"}
	var rejected_race: Dictionary = ACTIVE.save_checkpoint(newer, changed_at_lock, ACTIVE_PATH, _new)
	ok = ok and rejected_race.get("reason") == "checkpoint_changed" and calls[0] == 3 and FileAccess.get_sha256(ACTIVE_PATH) == stable_hash
	var file_lock := ATOMIC.lock_path_for(ACTIVE_PATH)
	var file_lock_created := DirAccess.make_dir_absolute(file_lock) == OK
	var uncertain: Dictionary = ACTIVE.save_checkpoint(newer, _new, ACTIVE_PATH, _new)
	var held := DirAccess.dir_exists_absolute(lock)
	var blocked_archive: Dictionary = ACTIVE.archive_checkpoint(stable_hash, ACTIVE_PATH)
	ok = ok and file_lock_created and uncertain.get("retain_lock", false) and held and blocked_archive.get("reason") == "checkpoint_write_locked" and FileAccess.get_sha256(ACTIVE_PATH) == stable_hash
	DirAccess.remove_absolute(file_lock)
	# Die behaltene Kampagnensperre haelt dieser Prozess (SP2/KE2: offene Besitzerdatei); die Pruefung gibt sie
	# kontrolliert frei, statt den Ordner von Hand zu loeschen.
	ok = ok and SAVE_LOCK.release(lock)
	var home_hash := FileAccess.get_sha256(HOME_PATH)
	var stale: Dictionary = HOME.save_pending_total_loss({"loss_id":"stale", "penalty":{}}, PENDING_PATH, HOME_PATH, "0".repeat(64))
	ok = ok and not stale.get("ok", false) and not FileAccess.file_exists(PENDING_PATH)
	var first: Dictionary = HOME.save_pending_total_loss({"loss_id":"first", "penalty":{}}, PENDING_PATH, HOME_PATH, home_hash)
	var pending_hash := FileAccess.get_sha256(PENDING_PATH)
	var second: Dictionary = HOME.save_pending_total_loss({"loss_id":"second", "penalty":{}}, PENDING_PATH, HOME_PATH, home_hash)
	ok = ok and first.get("ok",false) and not second.get("ok",false) and FileAccess.get_sha256(PENDING_PATH) == pending_hash
	var stale_path := DIRECTORY.path_join("stale_active.json")
	var seed: Dictionary = ACTIVE.save_checkpoint(old, _old, stale_path)
	var stale_hash := FileAccess.get_sha256(stale_path)
	var newer_save: Dictionary = ACTIVE.save_checkpoint(newer, _new, stale_path, _prior_home_changed)
	var stale_archive := stale_path.trim_suffix(".json") + ".retired-" + stale_hash + ".json"
	ok = ok and seed.get("ok",false) and newer_save.get("ok",false) and FileAccess.get_sha256(stale_archive) == stale_hash
	var interleave := DIRECTORY.path_join("interleave.json")
	var first_write: Dictionary = ACTIVE.save_checkpoint(old, _old, interleave)
	var first_version := String(first_write.get("written_version", ""))
	var second_write: Dictionary = ACTIVE.save_checkpoint(newer, _new, interleave, _old, first_version)
	var second_hash := FileAccess.get_sha256(interleave)
	var stale_retry: Dictionary = ACTIVE.save_checkpoint(old, _old, interleave, _new, first_version)
	ok = ok and first_write.get("ok",false) and second_write.get("ok",false) and first_version != second_write.get("written_version", "") and stale_retry.get("reason") == "active_checkpoint_changed" and FileAccess.get_sha256(interleave) == second_hash
	print("REVIEW_CAMPAIGN_CHECKPOINT_LOCK ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

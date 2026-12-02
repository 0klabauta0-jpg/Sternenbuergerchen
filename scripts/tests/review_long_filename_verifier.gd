extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
func _init() -> void:
	if not GUARD.verdict_from_environment().ok:
		quit(2)
		return
	var base := "user://review_long_component_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
	var ok := true
	for length in [230, 245]:
		var path := base.path_join("x".repeat(length) + ".json")
		var raw := FileAccess.open(path, FileAccess.WRITE)
		if raw == null:
			print("REVIEW_LONG_COMPONENT fixture failed length=", length + 5)
			quit(2)
			return
		raw.store_string("old")
		raw.close()
		var lock_path: String = ATOMIC.lock_path_for(path)
		ok = ok and DirAccess.make_dir_absolute(lock_path) == OK
		ok = ok and ATOMIC.write_text(path, "blocked") == ERR_BUSY and FileAccess.get_file_as_string(path) == "old"
		DirAccess.remove_absolute(lock_path)
		var result: int = ATOMIC.write_text(path, "new")
		ok = ok and result == OK and FileAccess.get_file_as_string(path) == "new"
		var exchange_info := {}
		var fail_exchange := func(_source: String, _target: String, backup: String) -> Dictionary:
			exchange_info["backup"] = backup
			return {"ok": false, "target_present": true, "backup_retained": false}
		var failed: int = ATOMIC.write_bytes(path, "rejected".to_utf8_buffer(), Callable(), fail_exchange)
		ok = ok and failed != OK and String(exchange_info.get("backup", "")).get_file().length() < 100 and FileAccess.get_file_as_string(path) == "new"
		print("REVIEW_LONG_COMPONENT length=%d error=%d" % [length + 5, result])
	print("REVIEW_LONG_COMPONENT %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

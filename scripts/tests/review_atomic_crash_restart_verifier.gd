extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	var case_name := OS.get_environment("SB_ATOMIC_CASE")
	if not isolation.ok or not case_name.begins_with("review_crash_"):
		quit(2)
		return
	var target := ("user://" + case_name).path_join("save.json")
	var absolute := ProjectSettings.globalize_path(target)
	var backup := absolute + ".backup"
	var lock := absolute + ".write-lock"
	if OS.get_environment("SB_CRASH_STAGE") == "during_write":
		var intact: bool = DirAccess.dir_exists_absolute(lock) and FileAccess.get_file_as_string(target) == "original-before-crash"
		intact = intact and ATOMIC.write_text(target, "new") == ERR_BUSY and DirAccess.dir_exists_absolute(lock)
		if intact:
			intact = DirAccess.remove_absolute(lock) == OK and ATOMIC.write_text(target, "after-recovery") == OK
		print("REVIEW_ATOMIC_CRASH_RESTART %s" % ["PASS" if intact else "FAIL"])
		quit(0 if intact else 1)
		return
	var ok: bool = DirAccess.dir_exists_absolute(lock) and FileAccess.file_exists(backup) and not FileAccess.file_exists(target)
	ok = ok and FileAccess.get_file_as_string(backup) == "original-before-crash"
	ok = ok and ATOMIC.write_text(target, "new") == ERR_BUSY and DirAccess.dir_exists_absolute(lock)
	# The orchestrator has observed the owned child terminate; this models the
	# documented manual recovery after all application instances have stopped.
	if ok:
		var backend = ClassDB.instantiate("NativeFileExchange")
		var other := FileAccess.open(target, FileAccess.WRITE)
		other.store_string("other-writer")
		other.close()
		ok = not bool(backend.call("restore_backup_if_missing", absolute, backup)) and FileAccess.get_file_as_string(target) == "other-writer" and FileAccess.file_exists(backup)
		if ok:
			ok = DirAccess.remove_absolute(absolute) == OK and bool(backend.call("restore_backup_if_missing", absolute, backup)) and DirAccess.remove_absolute(lock) == OK
	if ok:
		ok = FileAccess.get_file_as_string(target) == "original-before-crash" and ATOMIC.write_text(target, "after-recovery") == OK
	print("REVIEW_ATOMIC_CRASH_RESTART %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

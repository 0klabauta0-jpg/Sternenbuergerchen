extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if OS.get_name() != "Windows" or not GUARD.verdict_from_environment().ok:
		print("ISOLATION REFUSED")
		quit(2)
		return
	var base := "user://review_long_path_%d" % OS.get_process_id()
	for i in 4:
		base = base.path_join("segment_%d_" % i + "x".repeat(60))
	var path := base.path_join("profile.json")
	var absolute := ProjectSettings.globalize_path(path)
	var ok: bool = absolute.length() > 260
	var native = ClassDB.instantiate("NativeFileExchange")
	if not native.has_method("windows_extended_path"):
		print("FAIL: native path normalization API is missing")
		ok = false
	else:
		var drive: String = native.call("windows_extended_path", "C:/folder/file.json")
		var unc: String = native.call("windows_extended_path", "//server/share/file.json")
		var existing: String = native.call("windows_extended_path", "\\\\?\\C:\\folder\\file.json")
		ok = ok and drive == "\\\\?\\C:\\folder\\file.json" and unc == "\\\\?\\UNC\\server\\share\\file.json" and existing == drive
	var created := ATOMIC.write_text(path, "first")
	ok = ok and created == OK and FileAccess.get_file_as_string(path) == "first"
	if created != OK:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string("first")
			file.close()
	var replaced := ATOMIC.write_text(path, "second")
	ok = ok and replaced == OK and FileAccess.get_file_as_string(path) == "second"
	print("REVIEW_WINDOWS_LONG_PATH length=%d created=%d replaced=%d %s" % [absolute.length(), created, replaced, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

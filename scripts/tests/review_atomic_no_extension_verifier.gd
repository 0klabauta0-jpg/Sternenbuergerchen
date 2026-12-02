extends SceneTree

const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const PATH = "user://missing_file_exchange_fixture.json"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if OS.get_name() != "Windows" or not String(ProjectSettings.get_setting("application/config/name", "")).begins_with("SB-Codex-Review2-"):
		print("ISOLATION REFUSED")
		quit(2)
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("original")
	file.close()
	var before := FileAccess.get_sha256(PATH)
	var result: int = ATOMIC.write_bytes(PATH, "replacement".to_utf8_buffer())
	var ok: bool = not ClassDB.class_exists("NativeFileExchange") and result == ERR_UNAVAILABLE and FileAccess.get_sha256(PATH) == before
	print("REVIEW_ATOMIC_NO_EXTENSION %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

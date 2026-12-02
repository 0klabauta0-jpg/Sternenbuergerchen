extends Node

const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const PATH = "user://exported_file_exchange_probe.json"

func _ready() -> void:
	if not String(ProjectSettings.get_setting("application/config/name", "")).begins_with("SB-Codex-Review2-"):
		print("ISOLATION REFUSED")
		get_tree().quit(2)
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("before")
	file.close()
	var expect_native := OS.get_environment("SB_EXPECT_NATIVE") == "1"
	var result: int = ATOMIC.write_text(PATH, "after")
	var available := ClassDB.class_exists("NativeFileExchange")
	var content := FileAccess.get_file_as_string(PATH)
	var ok: bool = (available and result == OK and content == "after") if expect_native else (not available and result == ERR_UNAVAILABLE and content == "before")
	print("REVIEW_ATOMIC_EXPORTED expect_native=%s available=%s error=%d content=%s result=%s" % [expect_native, available, result, content, "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)

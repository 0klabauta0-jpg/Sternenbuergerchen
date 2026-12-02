extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")

func terminate_after_partial(file: FileAccess, data: PackedByteArray) -> bool:
	file.store_buffer(data.slice(0, 3))
	file.flush()
	OS.kill(OS.get_process_id())
	return false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	var case_name := OS.get_environment("SB_ATOMIC_CASE")
	if not isolation.ok or not case_name.begins_with("review_crash_"):
		quit(2)
		return
	var root_path := "user://" + case_name
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_path))
	var target := root_path.path_join("save.json")
	var file := FileAccess.open(target, FileAccess.WRITE)
	file.store_string("original-before-crash")
	file.flush()
	file.close()
	var absolute := ProjectSettings.globalize_path(target)
	if OS.get_environment("SB_CRASH_STAGE") == "during_write":
		ATOMIC.write_bytes(target, "replacement".to_utf8_buffer(), terminate_after_partial)
		quit(4)
		return
	if DirAccess.make_dir_absolute(absolute + ".write-lock") != OK or DirAccess.rename_absolute(absolute, absolute + ".backup") != OK:
		quit(3)
		return
	# Simulates termination after the old name was moved but before replacement.
	OS.kill(OS.get_process_id())

extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var ok: bool = preload("res://scripts/terrain/native_navigation_start_probe.gd").run()
	quit(0 if ok else 1)

extends SceneTree

const MOTION = preload("res://scripts/ui/ui_motion.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.get("ok", false):
		print("UI_MOTION_TEARDOWN refused: ", isolation.get("reason", ""))
		quit(2)
		return
	var control := Control.new()
	root.add_child(control)
	MOTION.pulse_start(control)
	var tween: Tween = MOTION.tween_of(control)
	var ref: WeakRef = weakref(tween)
	tween = null
	control.free()
	await process_frame
	await process_frame
	var ok: bool = ref.get_ref() == null
	print("UI_MOTION_TEARDOWN ", "PASS" if ok else "FAIL: tween retained after control was freed")
	quit(0 if ok else 1)

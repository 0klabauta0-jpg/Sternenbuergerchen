extends SceneTree

const FIXTURE = preload("res://scripts/tests/review_mission_timer_fixture.gd")
const WORLD_PAUSE = preload("res://scripts/core/world_pause_runtime.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.get("ok", false):
		print("TIMER refused: ", isolation.get("reason", ""))
		quit(2)
		return
	var flow = FIXTURE.new()
	root.add_child(flow)
	flow.set("_active_mission_started_at_msec", WORLD_PAUSE.world_now_msec(self))
	flow.set("_active_mission_time_limit_seconds", 1200.0)
	var start := Time.get_ticks_usec()
	var value: String = ""
	for i in 120:
		value = flow.call("_build_meta_mission_timer_text")
	var elapsed := Time.get_ticks_usec() - start
	var ok: bool = value == "20:00" and flow.resolution_calls == 0
	print("timer=%s resolution_calls=%d total_usec=%d result=%s" % [value, flow.resolution_calls, elapsed, "PASS" if ok else "FAIL"])
	flow.free()
	quit(0 if ok else 1)

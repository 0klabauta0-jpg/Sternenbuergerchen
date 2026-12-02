extends SceneTree

const WORLD_PAUSE = preload("res://scripts/core/world_pause_runtime.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SATELLITE := "res://maps/satellite_crash_site.json"

class BenchmarkFlow:
	extends "res://scripts/tests/review_mission_timer_real_fixture.gd"
	func _ready() -> void:
		set_process(false)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.get("ok", false):
		print("TIMER_BENCH refused: ", isolation.get("reason", ""))
		quit(2)
		return
	# Suppress session setup while retaining the real selection and timer code.
	var flow = BenchmarkFlow.new()
	root.add_child(flow)
	flow.set("_mission_catalog", [{"mission_id": "benchmark", "map_file_path": SATELLITE, "time_limit_seconds": 1200.0}])
	flow.set("_selected_mission_id", "benchmark")
	flow.call("_get_selected_mission_definition") # warm filesystem and script caches
	# Baseline: exactly the redundant definition lookup removed from each clock call.
	var baseline: Array = []
	for i in 6:
		var started := Time.get_ticks_usec()
		var definition: Dictionary = flow.call("_get_selected_mission_definition")
		baseline.append(Time.get_ticks_usec() - started)
		if int(definition.get("slot_count", 0)) <= 0:
			printerr("TIMER_BENCH invalid map resolution")
			flow.free()
			quit(1)
			return
	print("TIMER_BENCH baseline_definition_usec=", baseline)
	flow.set("_active_mission_started_at_msec", WORLD_PAUSE.world_now_msec(self))
	flow.set("_active_mission_time_limit_seconds", 1200.0)
	var fixed: Array = []
	for i in 6:
		var started := Time.get_ticks_usec()
		var timer: String = flow.call("_build_meta_mission_timer_text")
		fixed.append(Time.get_ticks_usec() - started)
		if timer != "20:00":
			printerr("TIMER_BENCH invalid timer: ", timer)
			flow.free()
			quit(1)
			return
	print("TIMER_BENCH fixed_timer_usec=", fixed, " slot_resolutions=", flow.timer_slot_resolutions)
	if flow.timer_slot_resolutions != 0:
		flow.free()
		quit(1)
		return
	flow.free()
	quit(0)

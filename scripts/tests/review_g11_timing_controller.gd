extends "res://scripts/tests/mission_tactical_sandbox_controller.gd"
## Test-only wrapper; parent executes the unchanged six real steps.
var review_g11_timings: Array[int] = []
var review_g11_active_ticks: int = 0

func _run_order_execution_step(delta: float) -> void:
	var started := Time.get_ticks_usec()
	if not _exec.phase_by_fireteam.is_empty():
		review_g11_active_ticks += 1
	super._run_order_execution_step(delta)
	review_g11_timings.append(Time.get_ticks_usec() - started)

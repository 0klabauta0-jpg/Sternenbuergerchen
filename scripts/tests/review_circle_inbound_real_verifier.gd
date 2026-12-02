extends "res://scripts/tests/review_active_inbound_real_verifier.gd"
## Same real campaign fixture, but explicitly request an arrival in the air.
func _wait(predicate: Callable, milliseconds: int, label: String) -> bool:
	var ready: bool = await super._wait(predicate, milliseconds, label)
	if ready and label.ends_with("actual outbound transit reaches waiting craft"):
		var mission: Node = _flow.get("_active_mission")
		var controller: Node = mission.get_node("TacticalController")
		var accepted: bool = controller.call("_select_arrival_mode", "circle")
		_check(accepted and String(controller.call("_effective_arrival_mode")) == "circle", "real campaign selected circling arrival")
	return ready

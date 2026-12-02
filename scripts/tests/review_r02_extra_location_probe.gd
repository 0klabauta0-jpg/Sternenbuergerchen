extends "res://scripts/tests/review_r02_different_selection_enet_verifier.gd"
## Identischer Einzeltest auf Basis und Kandidat: GM01-Lobby, dann dynamischer Zusatzort.

func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	print("R02_NATIVE_CLASS_AVAILABLE ", ClassDB.class_exists("NativeNavigationKernel"))
	await _case(GM, GM)
	print("REVIEW_R02_EXTRA_LOCATION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

func fixture(label: String, team: String) -> Dictionary:
	var result: Dictionary = super.fixture(label, team)
	result.world.local_location_changed.connect(func(_id: String, mission: Node):
		if not is_instance_valid(mission): return
		var sim: Node = mission.get_node_or_null("SimulationRoot")
		if sim != null: print("R02_NAV_BACKEND ", label, " ", sim.call("get_navigation_backend_debug_snapshot")))
	return result

extends SceneTree

const RESOURCE_OWNER = preload("res://scripts/core/location_resource_runtime.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

class CountingStock:
	extends "res://scripts/core/location_runtime_state.gd"
	var copies := 0
	func get_snapshot() -> Dictionary:
		copies += 1
		return super.get_snapshot()

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.get("ok", false):
		print("REVIEW_RESOURCE refused: ", isolation.get("reason", ""))
		quit(2)
		return
	var failures := 0
	for count in [1, 10, 50, 100]:
		var definitions := {}
		var positions := {}
		for i in count:
			var id := "site_%d" % i
			definitions[id] = {"quantity": 7, "grid": [i, 0]}
			positions[id] = Vector2(i, 0)
		var stock := CountingStock.new()
		stock.configure(definitions)
		for id in definitions: stock.discover(id)
		var owner = RESOURCE_OWNER.new()
		owner.set("_definitions", definitions)
		owner.set("_positions", positions)
		owner.set("_stock", stock)
		var samples: Array[int] = []
		var ok := true
		owner.get_snapshot() # warmup
		stock.copies = 0
		for sample in 30:
			var started := Time.get_ticks_usec()
			var result: Dictionary = owner.get_snapshot()
			samples.append(Time.get_ticks_usec() - started)
			ok = ok and result.sites.size() == count
		samples.sort()
		ok = ok and stock.copies == 30
		print("REVIEW_RESOURCE count=%d copies_per_call=%.1f median_us=%.1f samples=%s %s" % [count, float(stock.copies) / 30.0, float(samples[14] + samples[15]) / 2.0, str(samples), "PASS" if ok else "FAIL"])
		if not ok: failures += 1
		owner.free()
	print("REVIEW_RESOURCE failures=", failures)
	quit(1 if failures else 0)

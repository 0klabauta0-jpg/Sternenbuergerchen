extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## The inherited real sortie saves the active mission and reconstructs it.
## The home save starts in manual mode; the real approach switches to automatic.
## Stop after the active-continue checks, before the unrelated objective walk.

func _run() -> void:
	OS.set_environment("RUN_JOINED_ORBIT_TEST", "1")
	OS.set_environment("ORBIT_TEST_AUTOMATIC", "1")
	await super._run()

func _launch_and_land(scenario_id: String, map_path: String) -> bool:
	var landed: bool = await super._launch_and_land(scenario_id, map_path)
	if landed:
		_check(bool(_runtime.call("get_space_travel_snapshot", _craft_id).get("orbit_transit_automatic", false)), "H2: actual mission uses explicitly chosen automatic mode")
		var home: Dictionary = STORE.load_checkpoint().get("payload", {})
		_check(not Dictionary(home.get("orbit_auto_disabled", {})).has(_craft_id), "H2: previous home save has manual default")
		var capture = load("res://scripts/mission/campaign_active_mission_capture.gd")
		var attempt: Dictionary = capture.capture_components(_flow, _runtime)
		var deadline := Time.get_ticks_msec() + 30000
		while not attempt.get("ok", false) and Time.get_ticks_msec() < deadline:
			await create_timer(0.1).timeout
			attempt = capture.capture_components(_flow, _runtime)
		if attempt.get("ok", false):
			var systems: Dictionary = attempt.components.systems
			var codec = load("res://scripts/mission/checkpoint_value_codec.gd")
			var decoded: Dictionary = codec.decode_value(systems.get("payload"))
			var copy: Variant = JSON.parse_string(JSON.stringify(systems, "", true, true))
			var wire_decoded: Dictionary = codec.decode_value(copy.get("payload")) if copy is Dictionary else {"ok":false}
			var f := FileAccess.open("user://h2_systems_capture.json", FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(systems, "\t", true, true))
				f.close()
			print("H2_SYSTEMS_DIAGNOSTIC raw_decode=%s wire_decode=%s" % [decoded.get("ok", false), wire_decoded.get("ok", false)])
	return landed

func _wait(predicate: Callable, milliseconds: int, label: String) -> bool:
	var result: bool = await super._wait(predicate, milliseconds, label)
	if result and label == "actual mission reconstruction reaches a decision":
		_check(bool(_flow.get_meta("campaign_active_restore_complete", false)), "H2: actual active mission restored")
		_check(bool(_runtime.call("get_space_travel_snapshot", _craft_id).get("orbit_transit_automatic", false)), "H2: active checkpoint restores automatic over older manual home save")
	return result

func _move_and_use(_mission: Node, _interaction: String, _step: String, _map_path: String) -> bool:
	print("H2_ACTIVE: active-continue evidence complete; unrelated objective walk not run")
	return false

func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	print("H2_ACTIVE_CONTINUE passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

extends "res://scripts/tests/tanker_emergency_flow_verifier.gd"
## Manuelle Pause auf Basis und Reise (docs/tasks/MANUELLE_PAUSE_2026_12_01.md). Echte Kampagnenszene, echter Adapter, echter Flug
## (Abheben, Sprung zum Ortsorbit). Prueft: Meta-Ebene bleibt fuer Menues lebendig, Reise, Basispersonal und Meta-Uhren stehen,
## nach dem Fortsetzen laeuft die Reise weiter und kommt an. Braucht ein Wegwerfprofil (SB_REVIEW2_USER_DIR).
## Abschlusszeile: WORLD_PAUSE_META passed=%d failed=%d

const WPM_GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const WPM_PAUSE := preload("res://scripts/core/world_pause_runtime.gd")


func _run() -> void:
	var verdict: Dictionary = WPM_GUARD.verdict_from_environment()
	if not bool(verdict.get("ok", false)):
		print("WORLD_PAUSE_META refused: needs a throwaway profile (SB_REVIEW2_USER_DIR), nothing written. Reason: %s" % str(verdict.get("reason", "")))
		quit(2)
		return
	await _wpm_travel_and_base()
	print("WORLD_PAUSE_META passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)


func _wpm_frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func _wpm_travel_and_base() -> void:
	var pause: Node = root.get_node_or_null("WorldPause")
	if not _check(pause != null, "WorldPause autoload exists"): return
	var s: Dictionary = await _session(25.0)
	var flow: Node = s.flow
	var runtime: Node = s.runtime as Node
	_check(flow.is_in_group(WPM_PAUSE.GROUP_CONTEXT) and flow.is_in_group(WPM_PAUSE.GROUP_PRESENTATION), "meta flow is world context and presentation")
	_check(runtime.is_in_group(WPM_PAUSE.GROUP_WORLD) and flow.get_node("MissionHost").is_in_group(WPM_PAUSE.GROUP_WORLD), "singleplayer runtime and mission host are world nodes")
	var base_personnel: Node = runtime.get("_base_personnel") as Node

	# --- Pause an der Basis ----------------------------------------------------------------------------------------
	var result: Dictionary = pause.call("request_set_paused", true, "test")
	_check(bool(result.get("ok", false)) and paused, "base: pause accepted, tree paused")
	_check(flow.process_mode == Node.PROCESS_MODE_ALWAYS and flow.can_process(), "base: meta flow stays live for menus")
	var screen: Node = s.screen
	_check(screen.can_process(), "base: homebase screen stays operable")
	_check(not runtime.can_process(), "base: singleplayer runtime (base, travel) stands")
	if base_personnel != null:
		_check(not base_personnel.can_process(), "base: base personnel runtime stands")
	var services_before: float = float(flow.get("_singleplayer_services_elapsed"))
	var recovery_before: float = float(flow.get("_recovery_clock"))
	await _wpm_frames(20)
	_check(is_equal_approx(float(flow.get("_singleplayer_services_elapsed")), services_before) and is_equal_approx(float(flow.get("_recovery_clock")), recovery_before), "base: meta clocks (services, recovery) stand")
	pause.call("request_set_paused", false, "test")
	_check(not paused and flow.process_mode == Node.PROCESS_MODE_INHERIT and runtime.process_mode == Node.PROCESS_MODE_INHERIT, "base: resume restores process modes")
	await _wpm_frames(20)
	_check(not is_equal_approx(float(flow.get("_singleplayer_services_elapsed")), services_before) or not is_equal_approx(float(flow.get("_recovery_clock")), recovery_before), "base: meta clocks run again")

	# --- Pause auf der Reise ---------------------------------------------------------------------------------------
	var launch: Dictionary = _launch(s)
	if not _check(launch.get("ok", false) and _phase(s) == "orbit", "travel: launch to moon orbit accepted (%s)" % [launch]): return
	var jump: Dictionary = _jump(s)
	if not _check(bool(jump.get("ok", false)), "travel: quantum jump to site orbit accepted (%s)" % [jump]): return
	await _wpm_frames(10)
	pause.call("request_set_paused", true, "test")
	var frozen: String = str(s.runtime.get_space_travel_snapshot(s.craft_id))
	await _wpm_frames(60)
	await create_timer(0.3, true).timeout
	_check(str(s.runtime.get_space_travel_snapshot(s.craft_id)) == frozen, "travel: space travel state stands during pause")
	pause.call("request_set_paused", false, "test")
	var moved: bool = await _wait_for(s, func() -> bool: return str(s.runtime.get_space_travel_snapshot(s.craft_id)) != frozen, 5000)
	_check(moved, "travel: travel continues after resume")
	var arrived: bool = await _wait_for(s, func() -> bool: return _phase(s) == "orbit" and String(s.runtime.get_space_travel_snapshot(s.craft_id).get("orbit_id", "")) == _site_orbit(s), 40000)
	_check(arrived, "travel: ship arrives in the site orbit after resume (phase %s)" % _phase(s))
	await _close(s)
	await process_frame
	_check(not bool(pause.call("is_manually_paused")) and not paused, "closing the campaign leaves no pause behind")

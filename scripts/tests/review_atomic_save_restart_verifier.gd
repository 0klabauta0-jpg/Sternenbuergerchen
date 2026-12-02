extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SCENARIO = preload("res://scripts/mission/mission_scenario_data.gd")
const ROSTER = preload("res://scripts/meta/player_roster_store.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var isolated: Dictionary = GUARD.verdict_from_environment()
	if not isolated.ok:
		print("ISOLATION REFUSED: ", isolated.reason)
		quit(2)
		return
	var map = MAP.load_from_file("user://review_atomic_map.json")
	var scenario = SCENARIO.load_from_file("user://review_atomic_scenario.json")
	var roster: Dictionary = ROSTER.load_roster("review_atomic", "user://review_atomic_profile/roster_v1.json")
	var ok: bool = map.get_map_name() == "changed map" and scenario.scenario_id == "after" and roster.get("ok", false) and roster.roster.seed == "review_atomic_after"
	print("REVIEW_ATOMIC_RESTART %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

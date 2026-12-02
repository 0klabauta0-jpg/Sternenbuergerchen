extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SCENARIO = preload("res://scripts/mission/mission_scenario_data.gd")
const STORE = preload("res://scripts/meta/player_roster_store.gd")
const GENERATOR = preload("res://scripts/meta/start_roster_generator.gd")
const EDITOR: PackedScene = preload("res://scenes/editor/map_editor.tscn")
const MENU: PackedScene = preload("res://scenes/ui/main_menu.tscn")
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _run() -> void:
	if not GUARD.verdict_from_environment().ok:
		print("ISOLATION REFUSED")
		quit(2)
		return
	var base := "user://review_conflict_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
	var map_path := base.path_join("map.json")
	var scenario_path := base.path_join("scenario.json")
	var roster_path := base.path_join("roster_v1.json")
	var map = MAP.load_from_file("res://maps/test_mission.json")
	check(map.save_to_file(map_path) == OK, "map fixture")
	var scenario = SCENARIO.new({"scenario_id":"before", "display_name":"Before", "map_file_path":map_path})
	check(scenario.save_to_file(scenario_path) == OK, "scenario fixture")
	var roster: Dictionary = GENERATOR.generate_start_roster("conflict_before", 6, "conflict")
	check(STORE.save_roster(roster, "conflict", roster_path).ok, "roster fixture")
	var editors: Array = []
	for i in 2:
		var editor = EDITOR.instantiate()
		editor.set("map_file_path", map_path)
		editor.set("_palette_authoring_preferences_path", base.path_join("prefs_%d.json" % i))
		root.add_child(editor)
		for frame in 4: await process_frame
		check(editor.call("load_mission_scenario_for_editor", scenario_path), "editor loads scenario")
		editors.append(editor)
	var a = editors[0]
	var b = editors[1]
	a.get("_terrain_map_data").call("set_mission_slot_count", 1)
	a.call("_mark_dirty", true)
	check(int(a.call("_save_current_map")) == OK, "first map save")
	var current_hash := FileAccess.get_sha256(map_path)
	b.get("_terrain_map_data").call("set_mission_slot_count", 2)
	b.call("_mark_dirty", true)
	check(int(b.call("_save_current_map")) != OK and b.get("_dirty") and FileAccess.get_sha256(map_path) == current_hash, "stale map save refused with current bytes intact")
	check(String(b.get("_status_note")).contains("zwischenzeitlich"), "map conflict visible")
	a.call("set_mission_scenario_authoring_fields", {"scenario_id":"newer_scenario"})
	check(int(a.call("save_mission_scenario_from_editor", scenario_path)) == OK, "first scenario save")
	current_hash = FileAccess.get_sha256(scenario_path)
	b.call("set_mission_scenario_authoring_fields", {"scenario_id":"stale_scenario"})
	check(int(b.call("save_mission_scenario_from_editor", scenario_path)) != OK and b.get("_scenario_dirty") and FileAccess.get_sha256(scenario_path) == current_hash, "stale scenario save refused with current bytes intact")
	check(String(b.get("_scenario_feedback_text")).contains("zwischenzeitlich"), "scenario conflict visible")
	for editor in editors: editor.queue_free()
	for frame in 3: await process_frame
	var menus: Array = []
	for i in 2:
		var menu = MENU.instantiate()
		menu.set("_start_roster_profile_id", "conflict")
		menu.set("_start_roster_save_path", roster_path)
		root.add_child(menu)
		for frame in 3: await process_frame
		menus.append(menu)
	var first = menus[0]
	var second = menus[1]
	# Both instances observe the same durable state after startup normalization.
	for menu in menus:
		var loaded: Dictionary = STORE.load_roster("conflict", roster_path)
		check(loaded.ok, "team loaded for conflict")
		menu.set("_start_roster", loaded.roster)
		menu.set("_start_roster_version", loaded.version)
	first.set("_start_roster", GENERATOR.generate_start_roster("newer_team", 6, "conflict"))
	check(first.call("_save_start_roster_state", "test").ok, "first team save")
	current_hash = FileAccess.get_sha256(roster_path)
	second.set("_start_roster", GENERATOR.generate_start_roster("stale_team", 6, "conflict"))
	check(not second.call("_save_start_roster_state", "test").ok and FileAccess.get_sha256(roster_path) == current_hash, "stale team save refused with current bytes intact")
	check(String(second.get("_team_editor_save_error")).contains("zwischenzeitlich"), "team conflict visible")
	for menu in menus: menu.queue_free()
	for frame in 3: await process_frame
	print("REVIEW_VERSION_CONFLICT checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

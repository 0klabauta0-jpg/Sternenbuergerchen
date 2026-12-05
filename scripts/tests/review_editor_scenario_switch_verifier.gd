extends SceneTree

const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP_A = "res://maps/test_mission.json"
const MAP_B = "res://maps/test_mission_32x32_slots8.json"
const SCENARIO = "user://review_editor_switch_scenario.json"
const INVALID = "user://review_editor_switch_invalid.json"
var failures := 0
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func write_text(path: String, data: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data)

func _order_dict(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Dictionary(parsed) if parsed is Dictionary else {}

func _order_map(path: String) -> String:
	return String(_order_dict(path).get("map_file_path", ""))

func _order_has_point(path: String, interaction_id: String) -> bool:
	for point in Array(Dictionary(_order_dict(path).get("vertical_slice", {})).get("interaction_points", [])):
		if String(Dictionary(point).get("interaction_id", "")) == interaction_id:
			return true
	return false

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.ok:
		print("ISOLATION REFUSED: ", isolation.reason)
		quit(2)
		return
	var editor = EDITOR.instantiate()
	editor.set("map_file_path", MAP_A)
	editor.set("_palette_authoring_preferences_path", "user://review_editor_switch_prefs.json")
	root.add_child(editor)
	for i in 10: await process_frame
	var dialog: FileDialog = editor.get_node("UI/ScenarioLoadDialog")
	var confirm: ConfirmationDialog = editor.get_node("UI/DirtyConfirmDialog")
	for different in [false, true]:
		for map_dirty in [false, true]:
			for scenario_dirty in [false, true]:
				editor.call("_load_map", MAP_A)
				editor.call("set_mission_scenario_authoring_fields", {"scenario_id": "untouched"})
				editor.set("_current_scenario_path", "user://original.json")
				editor.set("_dirty", map_dirty)
				editor.set("_scenario_dirty", scenario_dirty)
				editor.get("_undo_stack").append({"action_name": "keep"})
				editor.get("_redo_stack").append({"action_name": "redo"})
				var undo_before: Array = editor.get("_undo_stack").duplicate(true)
				var redo_before: Array = editor.get("_redo_stack").duplicate(true)
				var original_map = editor.get("_terrain_map_data")
				var first_tile = original_map.call("get_tiles")[0]
				first_tile.set("cover_value", 0.37)
				var tile_before: Dictionary = first_tile.call("to_dict")
				var original_scenario: Dictionary = editor.call("get_current_mission_scenario_dict")
				var target_map: String = MAP_B if different else MAP_A
				write_text(SCENARIO, JSON.stringify({"scenario_id": "target", "display_name": "Target", "map_file_path": target_map}))
				dialog.file_selected.emit(SCENARIO)
				var warning_expected: bool = scenario_dirty or (map_dirty and different)
				var label := "different=%s map_dirty=%s scenario_dirty=%s" % [different, map_dirty, scenario_dirty]
				check(confirm.visible == warning_expected, label + " confirmation")
				if warning_expected:
					check(editor.get("_terrain_map_data") == original_map and editor.call("get_current_mission_scenario_dict") == original_scenario, label + " unchanged before decision")
					confirm.canceled.emit()
					confirm.hide()
					check(editor.get("_terrain_map_data") == original_map and editor.call("get_current_mission_scenario_dict") == original_scenario, label + " cancel contents")
					check(first_tile.call("to_dict") == tile_before, label + " cancel map content")
					check(editor.get("_current_map_path") == MAP_A and editor.get("_current_scenario_path") == "user://original.json", label + " cancel paths")
					check(editor.get("_dirty") == map_dirty and editor.get("_scenario_dirty") == scenario_dirty, label + " cancel dirty flags")
					check(editor.get("_undo_stack") == undo_before and editor.get("_redo_stack") == redo_before, label + " cancel history")
					dialog.file_selected.emit(SCENARIO)
					write_text(SCENARIO, "[]")
					confirm.confirmed.emit()
					confirm.hide()
					check(editor.get("_current_map_path") == target_map and editor.get("_current_scenario_path") == SCENARIO, label + " confirmed switch")
					check(String(editor.call("get_current_mission_scenario_dict").get("scenario_id", "")) == "target", label + " confirmed prepared scenario")
					if not different and map_dirty:
						check(editor.get("_dirty") and editor.get("_undo_stack").size() == 1, label + " confirmed same map stays edited")
				else:
					check(editor.get("_current_map_path") == target_map and editor.get("_current_scenario_path") == SCENARIO, label + " switches")
					if not different and map_dirty:
						check(editor.get("_dirty") and editor.get("_undo_stack").size() == 1, label + " map remains edited")
	editor.call("_load_map", MAP_A)
	editor.call("set_mission_scenario_authoring_fields", {"scenario_id": "protected"})
	var before: Dictionary = editor.call("get_current_mission_scenario_dict")
	write_text(INVALID, "[]")
	dialog.file_selected.emit(INVALID)
	check(editor.call("get_current_mission_scenario_dict") == before and editor.get("_current_map_path") == MAP_A, "invalid scenario preserves drafts")
	write_text(INVALID, JSON.stringify({"scenario_id": "target", "map_file_path": "user://missing_map.json"}))
	dialog.file_selected.emit(INVALID)
	check(editor.call("get_current_mission_scenario_dict") == before and editor.get("_current_map_path") == MAP_A, "missing map preserves drafts")
	# Befund ED6 (Code-Review 04.12.2026): Karte laden und Neue Karte fragen wie das Hauptmenue auch bei ungespeichertem Auftrag.
	var load_dialog: FileDialog = editor.get_node("UI/LoadDialog")
	var new_dialog = editor.call("_get_new_map_dialog")
	for action in ["load", "new"]:
		for map_dirty in [false, true]:
			for scenario_dirty in [false, true]:
				editor.call("_load_map", MAP_A)
				editor.set("_dirty", map_dirty)
				editor.set("_scenario_dirty", scenario_dirty)
				confirm.hide()
				load_dialog.hide()
				if new_dialog != null:
					new_dialog.hide()
				var label := "ED6 %s map_dirty=%s scenario_dirty=%s" % [action, map_dirty, scenario_dirty]
				var expected: bool = map_dirty or scenario_dirty
				editor.call("_on_load_pressed" if action == "load" else "_on_new_map_pressed")
				check(confirm.visible == expected, label + " confirmation")
				if not expected:
					var opened: bool = load_dialog.visible if action == "load" else (new_dialog == null or new_dialog.visible)
					check(opened, label + " opens dialog directly")
					continue
				check(String(editor.get("_pending_dialog_action")) == action and not load_dialog.visible, label + " waits for decision")
				confirm.canceled.emit()
				confirm.hide()
				check(editor.get("_current_map_path") == MAP_A and editor.get("_dirty") == map_dirty and editor.get("_scenario_dirty") == scenario_dirty, label + " cancel keeps map and order")
	load_dialog.hide()
	if new_dialog != null:
		new_dialog.hide()
	# Nacharbeit ED6: ein Auftrag haengt nach Kartenwechsel nicht an der fremden Karte und wird nicht umgehaengt.
	# Nur Wegwerfkopien unter user:// werden beschrieben; MAP_B wird nur gelesen.
	var own_map := "user://review_editor_switch_map_a.json"
	var order_a := "user://review_editor_switch_order_a.json"
	DirAccess.copy_absolute(ProjectSettings.globalize_path(MAP_A), ProjectSettings.globalize_path(own_map))
	editor.call("_load_map", own_map)
	var crate_tile = editor.get("_terrain_map_data").call("get_tiles")[40]
	editor.call("set_palette_type_for_authoring", "e2_kiste")
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", crate_tile.world_position)
	editor.call("commit_undo_transaction")
	editor.call("_save_current_map")
	check(int(editor.call("save_mission_scenario_from_editor", order_a)) == OK, "ED6b order A saved")
	var crate_id := "e2_crate_%d_%d" % [crate_tile.grid_position.x, crate_tile.grid_position.y]
	check(_order_map(order_a) == own_map and _order_has_point(order_a, crate_id), "ED6b order A belongs to map A with crate " + crate_id)
	check(bool(editor.call("load_mission_scenario_for_editor", order_a)) and not editor.get("_scenario_dirty"), "ED6b order A loaded clean")
	confirm.hide()
	editor.call("_on_load_pressed")
	check(not confirm.visible, "ED6b clean order: load asks nothing")
	load_dialog.hide()
	load_dialog.file_selected.emit(MAP_B)
	check(editor.get("_current_map_path") == MAP_B, "ED6b map B loaded")
	check(String(editor.get("_current_scenario_path")).is_empty() and not editor.get("_scenario_dirty"), "ED6b foreign order closed: no path, not dirty (%s)" % String(editor.get("_current_scenario_path")))
	check(String(editor.call("get_current_mission_scenario_dict").get("map_file_path", "")) == MAP_B, "ED6b fresh order belongs to map B")
	editor.call("save_mission_scenario_from_editor", order_a)
	check(_order_map(order_a) == own_map and _order_has_point(order_a, crate_id), "ED6b order A on disk keeps its map and crate")
	# zweite Sicherung: ausdruecklich in A's Datei speichern wird abgelehnt
	var refused: int = int(editor.call("save_mission_scenario_from_editor", order_a))
	check(refused != OK and String(editor.get("_scenario_feedback_text")).contains("anderen Karte"), "ED6b saving into another map's order is refused (%s)" % String(editor.get("_scenario_feedback_text")))
	# gleicher Karte: Auftrag bleibt
	check(bool(editor.call("load_mission_scenario_for_editor", order_a)), "ED6b order A loaded again")
	editor.call("_load_map", own_map)
	check(editor.get("_current_scenario_path") == order_a, "ED6b reloading the order's own map keeps the order")
	# Neu: frischer Auftrag
	editor.call("_create_new_map", Vector2i(16, 16))
	check(String(editor.get("_current_scenario_path")).is_empty() and not editor.get("_scenario_dirty"), "ED6b new map starts with a fresh order")
	# Rueckfragetext passt zum Ablauf
	editor.set("_scenario_dirty", true)
	editor.call("_on_load_pressed")
	check(confirm.visible and confirm.dialog_text.contains("Auftrag"), "ED6b dialog text names the order (%s)" % confirm.dialog_text)
	confirm.canceled.emit()
	confirm.hide()
	editor.queue_free()
	for i in 3: await process_frame
	print("REVIEW_EDITOR_SWITCH checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

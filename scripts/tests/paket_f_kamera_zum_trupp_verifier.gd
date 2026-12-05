extends SceneTree
## Paket F „Kamera zum Trupp“ (docs/tasks/PAKET_F_KAMERA_ZUM_TRUPP_2026_12_05.md).
## Kurzer Prüfer ohne Einsatzlauf: Ansicht allein, Controller als Unterklasse mit Truppliste und Ankern als Attrappe.

const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const CONTROLLER_PATH: String = "res://scripts/tests/mission_tactical_sandbox_controller.gd"
const FOCUS_PATH: String = "res://scripts/mission/fireteam_camera_focus.gd"
const HUD_LAYOUT_PATH: String = "res://scripts/ui/mission_a5_hud_layout.gd"
const ACTION: StringName = &"tactical_camera_focus_fireteam"
const UI_MOTION = preload("res://scripts/ui/ui_motion.gd")

const STUB_SOURCE: String = """extends "res://scripts/tests/mission_tactical_sandbox_controller.gd"
var stub_view = null
var stub_ids: PackedStringArray = []
var stub_anchors: Dictionary = {}
func _ready() -> void:
	pass
func _get_primary_3d_view():
	return stub_view
func _get_displayable_fireteam_ids() -> PackedStringArray:
	return stub_ids
func _get_selection_anchor_for_fireteam(fireteam_id: String) -> Node2D:
	return stub_anchors.get(fireteam_id, null)
func _set_selected_fireteams(next_ids: PackedStringArray, _should_emit_signal: bool = true) -> void:
	_selected_fireteam_ids = next_ids
func _has_tactical_ui_focus() -> bool:
	return false
func _can_edit_planning() -> bool:
	return false
"""

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: %s" % label)
	else:
		failed += 1
		print("FAIL: %s" % label)


func _grid(view, world: Vector2) -> Vector2:
	return Vector2(view.call("_world_to_grid_float", world))


func _world(view, grid: Vector2) -> Vector2:
	return Vector2(view.call("_grid_float_to_world", grid))


func _near(a: Vector2, b: Vector2, tolerance: float = 0.05) -> bool:
	return a.distance_to(b) <= tolerance


func _home_event() -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_HOME
	event.keycode = KEY_HOME
	event.pressed = true
	return event


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_check_input_map()
	_check_picker()
	var view = _make_view()
	_check_view(view)
	await _check_glide(view)
	_check_controller(view)
	_check_hud_button()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)


func _check_input_map() -> void:
	check(InputMap.has_action(ACTION), "Aktion tactical_camera_focus_fireteam existiert")
	if not InputMap.has_action(ACTION):
		return
	var has_home: bool = false
	for event in InputMap.action_get_events(ACTION):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_HOME:
			has_home = true
	check(has_home, "Taste ist Pos1")
	var conflicts: Array = []
	for action in InputMap.get_actions():
		if action == ACTION:
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_HOME:
				conflicts.append(String(action))
	check(conflicts.is_empty(), "Pos1 hat keine zweite Aktion (%s)" % [conflicts])


func _check_picker() -> void:
	check(ResourceLoader.exists(FOCUS_PATH), "Zielwahl fireteam_camera_focus.gd existiert")
	if not ResourceLoader.exists(FOCUS_PATH):
		return
	var focus = load(FOCUS_PATH)
	var ids := PackedStringArray(["ft1", "ft2", "ft3"])
	check(String(focus.pick_target(PackedStringArray(), PackedStringArray(), "", false)) == "", "ohne Trupp kein Ziel")
	check(String(focus.pick_target(ids, PackedStringArray(), "", false)) == "ft1", "ohne Auswahl erster Trupp")
	check(String(focus.pick_target(ids, PackedStringArray(["ft2"]), "", false)) == "ft2", "gewählter Trupp zuerst")
	check(String(focus.pick_target(ids, PackedStringArray(["ft2"]), "ft2", true)) == "ft3", "zweiter Druck: nächster Trupp")
	check(String(focus.pick_target(ids, PackedStringArray(["ft3"]), "ft3", true)) == "ft1", "nach dem letzten wieder der erste")
	check(String(focus.pick_target(ids, PackedStringArray(["ft2"]), "ft2", false)) == "ft2", "Kamera weggeschoben: zurück zum gewählten Trupp")
	check(String(focus.pick_target(ids, ids, "ft2", true)) == "ft3", "alle gewählt: der Reihe nach weiter")
	check(String(focus.pick_target(ids, PackedStringArray(["ft9"]), "", false)) == "ft1", "unbekannte Auswahl: erster Trupp")


func _make_view():
	var host := Node2D.new()
	root.add_child(host)
	var view = VIEW.new()
	view.name = "Primary3DView"
	host.add_child(view)
	view.set_process(false)
	view.set("_grid_size", Vector2i(100, 60))
	view.set("_active_grid_topology", "square8")
	view.set("_focus_grid_position", Vector2(50, 30))
	view.call("_update_camera_transform")
	return view


func _check_view(view) -> void:
	check(view.has_method("glide_focus_to_world_position"), "Ansicht hat glide_focus_to_world_position")
	if not view.has_method("glide_focus_to_world_position"):
		return
	UI_MOTION.set_reduced(true)
	var size_before: float = view.get_camera_size()
	view.call("glide_focus_to_world_position", _world(view, Vector2(10, 20)))
	check(_near(view.get_camera_focus_grid_position(), Vector2(10, 20)), "reduzierte Bewegung: Kamera springt sofort ans Ziel")
	check(not bool(view.call("is_focus_gliding")), "reduzierte Bewegung: keine Fahrt")
	check(is_equal_approx(view.get_camera_size(), size_before), "Zoom bleibt")
	view.call("glide_focus_to_world_position", _world(view, Vector2(400, -300)))
	var clamped: Vector2 = view.get_camera_focus_grid_position()
	check(clamped.x <= 102.01 and clamped.y >= -2.01, "Kartenrand begrenzt das Ziel (%s)" % clamped)
	view.call("focus_world_position", _world(view, Vector2(-300, 500)))
	var clamped2: Vector2 = view.get_camera_focus_grid_position()
	check(clamped2.x >= -2.01 and clamped2.y <= 62.01, "focus_world_position hält den Kartenrand (%s)" % clamped2)
	UI_MOTION.set_reduced(false)


func _check_glide(view) -> void:
	if not view.has_method("glide_focus_to_world_position"):
		return
	view.set("_focus_grid_position", Vector2(50, 30))
	view.call("_update_camera_transform")
	view.call("glide_focus_to_world_position", _world(view, Vector2(20, 40)))
	check(bool(view.call("is_focus_gliding")), "Fahrt läuft weich (nicht sofort am Ziel)")
	check(not _near(view.get_camera_focus_grid_position(), Vector2(20, 40)), "Fahrt beginnt am alten Fokus")
	var started_msec: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started_msec < 2000 and bool(view.call("is_focus_gliding")):
		await process_frame
	var waited: float = float(Time.get_ticks_msec() - started_msec) / 1000.0
	check(_near(view.get_camera_focus_grid_position(), Vector2(20, 40)), "Fahrt endet am Ziel")
	check(waited < 0.9, "Fahrt ist kurz (%.2f s)" % waited)


func _make_controller(view):
	var script := GDScript.new()
	script.source_code = STUB_SOURCE
	if script.reload() != OK:
		check(false, "Controller-Unterklasse lädt")
		return null
	var controller = script.new()
	controller.name = "TacticalInputController"
	controller.set_process(false)
	controller.set_physics_process(false)
	controller.set_process_unhandled_input(false)
	controller.set_process_input(false)
	root.add_child(controller)
	controller.set("stub_view", view)
	return controller


func _check_controller(view) -> void:
	if not view.has_method("glide_focus_to_world_position"):
		return
	var controller = _make_controller(view)
	if controller == null:
		return
	UI_MOTION.set_reduced(true)
	var anchors: Dictionary = {}
	var grids := {"ft1": Vector2(12, 14), "ft2": Vector2(70, 40), "ft3": Vector2(30, 55)}
	for id in grids.keys():
		var anchor := Node2D.new()
		root.add_child(anchor)
		anchor.global_position = _world(view, grids[id])
		anchors[id] = anchor
	controller.set("stub_ids", PackedStringArray(["ft1", "ft2", "ft3"]))
	controller.set("stub_anchors", anchors)
	controller.set("_selected_fireteam_ids", PackedStringArray())

	controller.call("_unhandled_input", _home_event())
	check(_near(view.get_camera_focus_grid_position(), grids["ft1"]), "Pos1 ohne Auswahl: Kamera auf erstem Trupp")
	check(PackedStringArray(controller.get("_selected_fireteam_ids")) == PackedStringArray(["ft1"]), "Pos1 ohne Auswahl wählt den ersten Trupp")
	controller.call("_unhandled_input", _home_event())
	check(_near(view.get_camera_focus_grid_position(), grids["ft2"]), "zweites Pos1: nächster Trupp")
	check(PackedStringArray(controller.get("_selected_fireteam_ids")) == PackedStringArray(["ft2"]), "zweites Pos1 wählt den nächsten Trupp")

	controller.set("_selected_fireteam_ids", PackedStringArray(["ft3"]))
	check(controller.has_method("_on_camera_focus_fireteam_pressed"), "Knopf-Handler existiert")
	if controller.has_method("_on_camera_focus_fireteam_pressed"):
		controller.call("_on_camera_focus_fireteam_pressed")
		check(_near(view.get_camera_focus_grid_position(), grids["ft3"]), "Knopf: Kamera auf gewähltem Trupp")
		view.call("focus_world_position", _world(view, Vector2(90, 5)))
		controller.call("_on_camera_focus_fireteam_pressed")
		check(_near(view.get_camera_focus_grid_position(), grids["ft3"]), "Kamera weggeschoben: Knopf holt den gewählten Trupp zurück")
		controller.call("_on_camera_focus_fireteam_pressed")
		check(_near(view.get_camera_focus_grid_position(), grids["ft1"]), "Knopf erneut: nach dem letzten wieder der erste")

	controller.set("stub_ids", PackedStringArray())
	controller.set("_selected_fireteam_ids", PackedStringArray())
	var before: Vector2 = view.get_camera_focus_grid_position()
	controller.call("_unhandled_input", _home_event())
	if controller.has_method("_on_camera_focus_fireteam_pressed"):
		controller.call("_on_camera_focus_fireteam_pressed")
	check(_near(view.get_camera_focus_grid_position(), before), "ohne Trupp: Kamera bleibt, kein Fehler")
	check(PackedStringArray(controller.get("_selected_fireteam_ids")).is_empty(), "ohne Trupp: keine Auswahl")
	controller.set("stub_view", null)
	controller.set("stub_ids", PackedStringArray(["ft1"]))
	controller.call("_unhandled_input", _home_event())
	check(true, "ohne Ansicht: kein Absturz")
	UI_MOTION.set_reduced(false)
	controller.queue_free()


func _check_hud_button() -> void:
	var layout = load(HUD_LAYOUT_PATH)
	var source: String = FileAccess.get_file_as_string(HUD_LAYOUT_PATH)
	check(source.contains("A5CameraFocusButton"), "Truppkarte baut den Knopf A5CameraFocusButton")
	check(source.contains("_on_camera_focus_fireteam_pressed"), "Knopf ruft _on_camera_focus_fireteam_pressed")
	check(layout != null and String(layout.get_script_constant_map().get("CAMERA_FOCUS_TOOLTIP", "")).contains("Pos1"), "Tooltip nennt die Taste Pos1")
	check(layout != null and String(layout.get_script_constant_map().get("CAMERA_FOCUS_TOOLTIP", "")).contains("Trupp"), "Tooltip sagt „Trupp“")
	var controller_source: String = FileAccess.get_file_as_string(CONTROLLER_PATH)
	check(controller_source.contains("Pos1 Kamera zum Trupp"), "Tastenlegende nennt Pos1")

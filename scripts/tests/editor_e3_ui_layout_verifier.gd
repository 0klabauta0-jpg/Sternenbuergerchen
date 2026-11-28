extends SceneTree
## Editor E3: Oberflaeche des Karten-Editors, kopflos bei 1920x1080 und 1280x720 (logisch, wie root.content_scale_size).
## Teile: M Rechnung, A Ueberdeckung, B Klickflaechen, C Leiste, D Sperrgruende, E Texte, F Schrift/Form, G Reiter/Suche,
## H Strg+Z/Strg+Y, I nichts verschluckt, J Eigenschaftsfeld, K Vorschaubilder, L Hauptmenue.
const EDITOR_SCENE: PackedScene = preload("res://scenes/editor/map_editor.tscn")
const LAYOUT: GDScript = preload("res://scripts/editor/map_editor_layout.gd")
const RESOLUTIONS: Array = [Vector2i(1920, 1080), Vector2i(1280, 720)]
const PREFS_SCRATCH: String = "user://editor_e3_ui_layout_verifier_prefs.json"

var _passed: int = 0
var _failed: int = 0
var _current_resolution: Vector2i = Vector2i(1920, 1080)


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s [%dx%d]" % [label, _current_resolution.x, _current_resolution.y])
	else:
		_failed += 1
		print("FAIL: %s [%dx%d]" % [label, _current_resolution.x, _current_resolution.y])


func _mess(text: String) -> void:
	print("MESS: %s [%dx%d]" % [text, _current_resolution.x, _current_resolution.y])


func _run() -> void:
	_check_layout_math_all()
	for resolution in RESOLUTIONS:
		_current_resolution = resolution
		_set_size(resolution)
		var editor = await _open_editor(Vector2i(16, 16))
		await _check_layout(editor)
		await _check_map_click_free(editor)
		editor.queue_free()
		await process_frame
	print("EDITOR_E3_UI_LAYOUT passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _set_size(resolution: Vector2i) -> void:
	root.size = resolution
	root.content_scale_size = resolution


func _settle(frames: int = 8) -> void:
	for _i in range(frames):
		await process_frame


func _open_editor(grid_size: Vector2i):
	var editor = EDITOR_SCENE.instantiate()
	editor.set("_palette_authoring_preferences_path", PREFS_SCRATCH)
	root.add_child(editor)
	await _settle(8)
	editor.call("_create_new_map", grid_size)
	await _settle(8)
	return editor


# --- Hilfen -----------------------------------------------------------------------------------------------------

func _view_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size))


func _in_window_popup(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent != null and parent != root:
		if parent is Window:
			return true
		parent = parent.get_parent()
	return false


## Sichtbares Rechteck: globales Rechteck, geschnitten mit allen klippenden Vorfahren. Leer = weggescrollt.
func _visible_rect_of(control: Control) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	var parent: Node = control.get_parent()
	while parent != null:
		var parent_control := parent as Control
		if parent_control != null and (parent_control is ScrollContainer or parent_control.clip_contents):
			rect = rect.intersection(parent_control.get_global_rect())
			if rect.size.x <= 0.0 or rect.size.y <= 0.0:
				return Rect2()
		parent = parent.get_parent()
	return rect


func _collect_operable(node: Node, out: Array) -> void:
	if node is Window and node != root:
		return
	var control := node as Control
	if control != null and control.is_visible_in_tree() and not _in_window_popup(control):
		if control is BaseButton or control is LineEdit or control is SpinBox or control is ItemList or control is Range:
			out.append(control)
	for child in node.get_children():
		_collect_operable(child, out)


func _operable_controls(editor: Node) -> Array:
	var out: Array = []
	_collect_operable(editor.get_node("UI"), out)
	return out


func _area(rect: Rect2) -> float:
	return maxf(rect.size.x, 0.0) * maxf(rect.size.y, 0.0)


func _is_ancestor_pair(a: Node, b: Node) -> bool:
	return a.is_ancestor_of(b) or b.is_ancestor_of(a)


# --- M: reine Rechnung ------------------------------------------------------------------------------------------

func _check_layout_math_all() -> void:
	for resolution in RESOLUTIONS:
		_current_resolution = resolution
		var view := Vector2(resolution)
		var default_collapsed: bool = LAYOUT.default_rail_collapsed(view.x)
		for collapsed in [default_collapsed, not default_collapsed]:
			for window_open in [true, false]:
				var rail_width: float = LAYOUT.RAIL_WIDTH_COLLAPSED if collapsed else LAYOUT.RAIL_WIDTH_EXPANDED
				var rects: Dictionary = LAYOUT.compute(view, rail_width, window_open)
				var names: Array = ["top_bar", "tool_bar", "rail", "window", "object_panel", "status_bar"]
				var label: String = "Rechnung (eingeklappt=%s, Fenster=%s)" % [str(collapsed), str(window_open)]
				var inside: bool = true
				var overlap: bool = false
				for index in range(names.size()):
					var rect_a: Rect2 = rects[names[index]]
					if rect_a.size.x > 0.0 and not Rect2(Vector2.ZERO, view).encloses(rect_a):
						inside = false
					for other in range(index + 1, names.size()):
						var rect_b: Rect2 = rects[names[other]]
						if _area(rect_a.intersection(rect_b)) > 1.0:
							overlap = true
				_check(inside, "%s: alle Rechtecke im Bild" % label)
				_check(not overlap, "%s: keine Ueberdeckung" % label)
				var map_rect: Rect2 = rects["map"]
				var map_overlap: bool = false
				for name in names:
					if _area(map_rect.intersection(rects[name])) > 1.0:
						map_overlap = true
				_check(not map_overlap, "%s: Karte frei von Bedienflaechen" % label)
				if collapsed == default_collapsed and window_open:
					_check(map_rect.size.x >= LAYOUT.min_map_width(view.x), "%s: Karte mindestens %.0f breit (%.0f)" % [label, LAYOUT.min_map_width(view.x), map_rect.size.x])
				else:
					_check(map_rect.size.x >= 400.0, "%s: Karte mindestens 400 breit (%.0f)" % [label, map_rect.size.x])


# --- A: Ueberdeckung --------------------------------------------------------------------------------------------

func _check_layout(editor: Node) -> void:
	var controls: Array = _operable_controls(editor)
	_check(controls.size() > 10, "Bedienelemente gefunden (%d)" % controls.size())
	var view: Rect2 = _view_rect()
	var out_of_view: PackedStringArray = PackedStringArray()
	var overlaps: PackedStringArray = PackedStringArray()
	var rects: Array = []
	for control in controls:
		var rect: Rect2 = _visible_rect_of(control)
		rects.append(rect)
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		if not view.grow(0.5).encloses(rect):
			out_of_view.append(str(editor.get_path_to(control)))
	for i in range(controls.size()):
		var rect_a: Rect2 = rects[i]
		if _area(rect_a) <= 0.0:
			continue
		for j in range(i + 1, controls.size()):
			var rect_b: Rect2 = rects[j]
			if _area(rect_b) <= 0.0 or _is_ancestor_pair(controls[i], controls[j]):
				continue
			if _area(rect_a.intersection(rect_b)) > 1.0:
				overlaps.append("%s x %s" % [editor.get_path_to(controls[i]), editor.get_path_to(controls[j])])
	_check(out_of_view.is_empty(), "alle Bedienelemente ganz im Bild %s" % str(out_of_view))
	_check(overlaps.is_empty(), "keine Ueberdeckung zwischen Bedienelementen %s" % str(overlaps.slice(0, 6)))


# --- I1: kein Control ueber der Kartenmitte ------------------------------------------------------------------------

func _check_map_click_free(editor: Node) -> void:
	var rects: Dictionary = LAYOUT.compute(Vector2(root.get_visible_rect().size), float(editor.call("_get_rail_width_for_layout")), bool(editor.call("_is_rail_window_open")))
	var map_rect: Rect2 = rects["map"]
	var point: Vector2 = map_rect.get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	await process_frame
	await process_frame
	var hovered: Control = root.gui_get_hovered_control()
	_check(hovered == null, "I1: Kartenmitte (%d, %d) trifft kein Bedienelement (%s)" % [int(point.x), int(point.y), str(hovered.get_path()) if hovered != null else "-"])

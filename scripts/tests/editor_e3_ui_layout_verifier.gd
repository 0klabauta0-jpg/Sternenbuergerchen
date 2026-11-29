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
		await _check_click_areas(editor)
		await _check_rail(editor)
		await _check_locked(editor)
		await _check_map_click_free(editor)
		editor.queue_free()
		await process_frame
		_current_resolution = resolution
		_set_size(resolution)
		var text_editor = await _open_editor(Vector2i(16, 16))
		await _check_texts(text_editor)
		await _check_font_and_shape(text_editor)
		text_editor.queue_free()
		await process_frame
		await _check_main_menu_button(resolution)
	_current_resolution = Vector2i(1920, 1080)
	_set_size(_current_resolution)
	await _check_locked_fixed_layout()
	await _check_palette_filter()
	await _check_undo_redo_keys()
	await _check_input_not_swallowed()
	await _check_object_panel()
	await _check_previews()
	await _check_hauptmenue_knopf()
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
	for panel_name in ["TopBar", "ToolBar", "EditorRail", "PalettePanel", "PropertyPanel", "ObjectPanel", "StatusBar"]:
		var panel := editor.get_node("UI/%s" % panel_name) as Control
		_mess("%s rect=%s min=%s visible=%s" % [panel_name, str(panel.get_global_rect()), str(panel.get_combined_minimum_size()), str(panel.visible)])
	_mess("Kartenrechteck laut Editor: %s" % str(editor.call("get_editor_map_rect")))
	for child in editor.get_node("UI/PalettePanel/Margin/VBox").get_children():
		var child_control := child as Control
		if child_control != null:
			_mess("  Palette/%s rect=%s min=%s" % [child.name, str(child_control.get_global_rect()), str(child_control.get_combined_minimum_size())])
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


func _move_mouse(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	await process_frame
	await process_frame


func _click_at(point: Vector2) -> void:
	await _move_mouse(point)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event)
		await process_frame
	await process_frame


func _corner_points(rect: Rect2) -> Array:
	var inset: float = 3.0
	return [
		rect.get_center(),
		rect.position + Vector2(inset, inset),
		Vector2(rect.end.x - inset, rect.position.y + inset),
		Vector2(rect.position.x + inset, rect.end.y - inset),
		rect.end - Vector2(inset, inset),
	]


func _hover_hits(control: Control, point: Vector2) -> bool:
	await _move_mouse(point)
	var hovered: Control = root.gui_get_hovered_control()
	return hovered != null and (hovered == control or control.is_ancestor_of(hovered))


func _press_key(keycode: Key, ctrl: bool = false, shift: bool = false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		root.push_input(event)
		await process_frame
	await process_frame


# --- B: Klickflaechen der Werkzeugknoepfe ---------------------------------------------------------------------------

func _check_click_areas(editor: Node) -> void:
	var expected_tools: Dictionary = {
		"setzen": "terrain_brush",
		"auswaehlen": "select",
		"drehen": "rotate",
		"loeschen": "eraser",
		"boden": "terrain_brush",
		"hoehe": "height",
	}
	var heights: Array = []
	for tool_id in expected_tools.keys():
		var button := editor.get_node_or_null("UI/ToolBar/Margin/HBox/ToolButton_%s" % tool_id) as Button
		_check(button != null and button.is_visible_in_tree() and not button.disabled, "B: ToolButton_%s sichtbar und frei" % tool_id)
		if button == null:
			continue
		heights.append(roundi(button.size.y))
		var all_hit: bool = true
		var miss: String = ""
		for point in _corner_points(_visible_rect_of(button)):
			if not await _hover_hits(button, point):
				all_hit = false
				var hovered_control: Control = root.gui_get_hovered_control()
				miss += " [%s -> %s]" % [str(point), str(hovered_control.get_path()) if hovered_control != null else "nichts"]
		_check(all_hit, "B: ToolButton_%s ganz klickbar (Mitte und vier Ecken)%s" % [tool_id, miss])
		for corner_index in [1, 4]:
			editor.call("set_authoring_tool", "select")
			await _click_at(_corner_points(_visible_rect_of(button))[corner_index])
			var active: String = String(editor.call("_get_active_authoring_tool"))
			var surface_ok: bool = true
			if tool_id == "boden":
				surface_ok = String(editor.get("_selected_type_id")).is_empty()
			if tool_id == "setzen":
				surface_ok = not String(editor.get("_selected_type_id")).is_empty()
			_check(active == String(expected_tools[tool_id]) and surface_ok, "B: Klick auf Ecke %d von ToolButton_%s wechselt zu %s (war %s)" % [corner_index, tool_id, expected_tools[tool_id], active])
	var same_height: bool = true
	for h in heights:
		if h != heights[0]:
			same_height = false
	_check(same_height, "B: alle Werkzeugknoepfe gleich hoch %s" % str(heights))
	# Tasten 1 bis 6
	var key_tools: Array = ["terrain_brush", "select", "rotate", "eraser", "terrain_brush", "height"]
	for index in range(6):
		await _press_key(KEY_1 + index)
		_check(String(editor.call("_get_active_authoring_tool")) == String(key_tools[index]), "B: Taste %d wechselt zu %s" % [index + 1, key_tools[index]])
	await _press_key(KEY_1)


# --- C: Leiste --------------------------------------------------------------------------------------------------

func _check_rail(editor: Node) -> void:
	var rail = editor.get_node("UI/EditorRail")
	var ids: Array = ["bauteile", "karte", "marker", "auftrag", "pruefen"]
	_check(rail.get_window_ids().size() >= 5, "C: fuenf Fenster an der Leiste (%s)" % str(rail.get_window_ids()))
	rail.set_collapsed(false)
	await _settle(3)
	for window_id in ids:
		var button := rail.get_button(window_id) as Button
		_check(button != null and button.is_visible_in_tree(), "C: RailButton_%s sichtbar" % window_id)
		if button == null:
			continue
		if rail.get_open_window_id() == window_id:
			await _click_at(button.get_global_rect().get_center())
			_check(rail.get_visible_window_count() == 0, "C: zweiter Klick schliesst %s" % window_id)
		await _click_at(_corner_points(_visible_rect_of(button))[1])
		_check(rail.get_open_window_id() == window_id and rail.get_visible_window_count() == 1, "C: Klick auf %s oeffnet genau ein Fenster" % window_id)
		await _settle(2)
		await _check_layout(editor)
	# A oeffnen, dann B: nur B
	rail.open_window("bauteile")
	rail.open_window("marker")
	_check(rail.get_visible_window_count() == 1 and rail.get_open_window_id() == "marker", "C: erst Bauteile, dann Marker: nur Marker offen")
	# Einklappen
	var toggle: Button = rail.get_toggle_button()
	await _click_at(toggle.get_global_rect().get_center())
	_check(rail.is_collapsed() and rail.get_rail_width() <= 56.0, "C: eingeklappt hoechstens 56 breit (%.0f)" % rail.get_rail_width())
	await _settle(3)
	var all_reachable: bool = true
	var tips_ok: bool = true
	for window_id in ids:
		var button := rail.get_button(window_id) as Button
		if not button.is_visible_in_tree() or button.size.x < 43.5 or button.size.y < 43.5:
			all_reachable = false
		for point in _corner_points(_visible_rect_of(button)):
			if not await _hover_hits(button, point):
				all_reachable = false
		if not button.tooltip_text.contains(String(RAIL_LABELS[window_id])):
			tips_ok = false
	_check(all_reachable, "C: eingeklappt sind alle fuenf Knoepfe ganz klickbar (mindestens 44 x 44)")
	_check(tips_ok, "C: eingeklappt nennt jeder Tooltip die Beschriftung")
	var rects: Dictionary = LAYOUT.compute(Vector2(root.get_visible_rect().size), rail.get_rail_width(), true)
	var window_rect: Rect2 = (editor.get_node("UI/PropertyPanel") as Control).get_global_rect()
	_check(absf(window_rect.position.x - (rail.get_rail_width() + LAYOUT.GAP)) < 1.5 and absf(window_rect.position.x - rects["window"].position.x) < 1.5, "C: eingeklappt beginnt das Fenster bei Leiste + 6 (%.0f)" % window_rect.position.x)
	await _check_layout(editor)
	await _click_at(toggle.get_global_rect().get_center())
	_check(not rail.is_collapsed(), "C: Ausklappen stellt die Leiste wieder her")
	# set_inspector_section_collapsed oeffnet das Fenster
	editor.call("set_inspector_section_collapsed", "markers", false)
	_check(rail.get_open_window_id() == "marker" and rail.get_visible_window_count() == 1, "C: set_inspector_section_collapsed(markers) oeffnet das Marker-Fenster")
	rail.set_collapsed(LAYOUT.default_rail_collapsed(float(root.get_visible_rect().size.x)))
	rail.open_window("bauteile")
	await _settle(3)


const RAIL_LABELS: Dictionary = {"bauteile": "Bauteile", "karte": "Karte", "marker": "Marker", "auftrag": "Auftrag", "pruefen": "Prüfen"}


# --- D: Sperrgruende ----------------------------------------------------------------------------------------------

func _locked_controls(editor: Node) -> Array:
	var found: Array = []
	var controls: Array = _operable_controls(editor)
	for control in controls:
		var locked: bool = false
		if control is BaseButton and (control as BaseButton).disabled:
			locked = true
		elif control is SpinBox and not (control as SpinBox).editable:
			locked = true
		elif control is LineEdit and not control.get_parent() is SpinBox and not (control as LineEdit).editable:
			locked = true
		if locked:
			found.append(control)
	return found


func _check_locked(editor: Node) -> void:
	var rail = editor.get_node("UI/EditorRail")
	for window_id in ["bauteile", "karte", "marker", "pruefen"]:
		rail.open_window(window_id)
		await _settle(2)
		var missing: PackedStringArray = PackedStringArray()
		for control in _locked_controls(editor):
			var tip: String = String(control.tooltip_text).strip_edges()
			if tip.length() < 8:
				missing.append(str(editor.get_path_to(control)))
		_check(missing.is_empty(), "D: jedes gesperrte Element im Fenster %s hat einen Grund im Tooltip %s" % [window_id, str(missing)])
	rail.open_window("bauteile")
	await _settle(2)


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


# --- E: Texte ---------------------------------------------------------------------------------------------------

# Nur Woerter, die es im Deutschen nicht gibt (NICHT: Status, Filter, Rot, OK, Marker, Editor, Mission, Test, Radius, Sand).
const ENGLISH: Array = ["map", "save", "load", "undo", "redo", "new", "brush", "tile", "tiles", "select", "eraser", "erase", "height",
	"patrol", "clear", "scale", "fav", "clr", "use", "settings", "scenario", "spawn", "objective", "cover", "walkable",
	"blocks", "los", "surface", "edge", "grid", "slots", "errors", "warnings", "check", "tool", "asset", "assets",
	"live", "enemies", "waves", "delay", "time", "facing", "heavy", "comms", "risk", "apply", "remove", "add", "preset",
	"open", "wall", "road", "pipe", "cliff", "floor", "door", "ground", "rock", "water", "none", "unsaved", "properties",
	"needs", "attention", "ready", "done", "cancel", "yes", "delete", "rotate", "left", "right", "line", "search"]
const ERSATZ_UMLAUT: Array = ["fuer", "hoehe", "gebaeude", "waehl", "aender", "zurueck", "oeffn", "ueber", "groess", "loesch",
	"gelaende", "oberflaeche", "naechst", "koenn", "muess", "schluessel", "gewaehlt", "geschuetzt", "verfuegbar"]


func _collect_texts(node: Node, out: Array, skip_scenario: bool) -> void:
	if node is FileDialog:
		out.append([node, "title", (node as FileDialog).title])
		return
	if node.name == "MissionScenarioPanel" and skip_scenario:
		return
	var control := node as Control
	if control != null:
		if "text" in control and control.get("text") is String and not (control is TextEdit):
			var own_text: String = String(control.get("text"))
			if not (control is LineEdit) and not own_text.is_empty():
				out.append([node, "text", own_text])
		if control.tooltip_text != "":
			out.append([node, "tooltip", control.tooltip_text])
		if control is LineEdit and (control as LineEdit).placeholder_text != "":
			out.append([node, "placeholder", (control as LineEdit).placeholder_text])
		if control is OptionButton:
			for index in range((control as OptionButton).item_count):
				out.append([node, "item", (control as OptionButton).get_item_text(index)])
		if control is ItemList:
			for index in range((control as ItemList).item_count):
				out.append([node, "item", (control as ItemList).get_item_text(index)])
				out.append([node, "itemtip", (control as ItemList).get_item_tooltip(index)])
	if node is Window:
		out.append([node, "title", (node as Window).title])
		if node is AcceptDialog:
			out.append([node, "dialog", (node as AcceptDialog).dialog_text])
			out.append([node, "ok", (node as AcceptDialog).ok_button_text])
		if node is ConfirmationDialog:
			out.append([node, "cancel", (node as ConfirmationDialog).get_cancel_button().text])
	if node is PopupMenu:
		for index in range((node as PopupMenu).item_count):
			out.append([node, "item", (node as PopupMenu).get_item_text(index)])
			out.append([node, "itemtip", (node as PopupMenu).get_item_tooltip(index)])
	for child in node.get_children():
		_collect_texts(child, out, skip_scenario)


func _word_problems(text: String) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	for token in text.replace("\n", " ").split(" ", false):
		var raw: String = String(token)
		var inner_dot: bool = raw.find(".") >= 0 and raw.find(".") < raw.length() - 1
		if raw.contains("_") or raw.contains("/") or inner_dot:
			continue
		var has_digit: bool = false
		for index in range(raw.length()):
			if raw.unicode_at(index) >= 48 and raw.unicode_at(index) <= 57:
				has_digit = true
		if has_digit:
			continue
		var word: String = ""
		for index in range(raw.length()):
			var code: int = raw.unicode_at(index)
			var is_letter: bool = (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code in [196, 214, 220, 228, 246, 252, 223]
			if is_letter:
				word += raw.substr(index, 1)
			else:
				if not word.is_empty():
					_append_word_problem(word, problems)
				word = ""
		if not word.is_empty():
			_append_word_problem(word, problems)
	return problems


func _append_word_problem(word: String, problems: PackedStringArray) -> void:
	var lowered: String = word.to_lower()
	if ENGLISH.has(lowered):
		problems.append(word)
		return
	for part in ERSATZ_UMLAUT:
		if lowered.contains(String(part)):
			problems.append(word)
			return


func _check_texts(editor: Node) -> void:
	var rail = editor.get_node("UI/EditorRail")
	rail.set_collapsed(false)
	var found: Array = []
	# Keine Ausnahme mehr (F6 entfernt): E2 hat das Auftragsfenster, seine Dateidialoge und die Markertyp-Namen uebersetzt.
	_collect_texts(editor.get_node("UI"), found, false)
	var marker_exception_nodes: PackedStringArray = PackedStringArray()
	var offenders: PackedStringArray = PackedStringArray()
	var exceptions: PackedStringArray = PackedStringArray()
	for entry in found:
		var node: Node = entry[0]
		var text: String = String(entry[2])
		var problems: PackedStringArray = _word_problems(text)
		if problems.is_empty():
			continue
		var line: String = "%s [%s] '%s' -> %s" % [str(editor.get_path_to(node)), entry[1], text.substr(0, 60), str(problems)]
		if marker_exception_nodes.has(String(node.name)):
			exceptions.append(line)
		else:
			offenders.append(line)
	_check(offenders.is_empty(), "E: kein englisches Wort und kein Ersatz-Umlaut in der Oberflaeche (%d Treffer)" % offenders.size())
	for line in offenders:
		print("  TREFFER: %s" % line)
	var scenario_found: Array = []
	var scenario_panel := editor.get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionScenarioPanel")
	if scenario_panel != null:
		_collect_texts(scenario_panel, scenario_found, false)
	var scenario_hits: int = 0
	for entry in scenario_found:
		if not _word_problems(String(entry[2])).is_empty():
			scenario_hits += 1
	_check(scenario_hits == 0 and exceptions.is_empty(), "E: Auftragsfenster, Dateidialoge und Marker-Typnamen ohne Englisch (%d Treffer im Auftragsfenster)" % scenario_hits)
	var marker_names_ok: bool = true
	var marker_catalog: GDScript = load("res://scripts/terrain/terrain_marker_catalog.gd")
	for context_id in ["mission", "all", "authoring"]:
		for type_variant in PackedStringArray(marker_catalog.call("get_type_ids_for_context", context_id, true)):
			var display: String = String(marker_catalog.call("get_display_name", String(type_variant)))
			if not _word_problems(display).is_empty():
				marker_names_ok = false
				print("  TREFFER Markertyp: %s -> %s" % [display, str(_word_problems(display))])
	_check(marker_names_ok, "E: Anzeigenamen des Marker-Katalogs ohne Englisch")


# --- F: Schrift und Form ------------------------------------------------------------------------------------------

const ALLOWED_FONT_SIZES: Array = [13, 14, 18]


func _check_font_and_shape(editor: Node) -> void:
	var rail = editor.get_node("UI/EditorRail")
	var bad_fonts: PackedStringArray = PackedStringArray()
	var bad_shapes: PackedStringArray = PackedStringArray()
	var controls: Array = []
	for window_id in ["bauteile", "karte", "marker", "auftrag", "pruefen"]:
		rail.open_window(window_id)
		await _settle(2)
		_collect_visible_text_controls(editor.get_node("UI"), controls)
	for control in controls:
		var size: int = control.get_theme_font_size("font_size")
		if not ALLOWED_FONT_SIZES.has(size):
			bad_fonts.append("%s=%d" % [str(editor.get_path_to(control)), size])
		if control is Button and not (control is CheckBox) and not (control is ColorPickerButton) and not (control is MenuButton):
			var style: StyleBox = control.get_theme_stylebox("normal")
			var flat := style as StyleBoxFlat
			if flat == null or flat.corner_radius_top_left != 5 or flat.border_width_left != 1:
				bad_shapes.append(str(editor.get_path_to(control)))
	_check(bad_fonts.is_empty(), "F: Schriftgroessen nur 13, 14 und 18 %s" % str(bad_fonts.slice(0, 6)))
	_check(bad_shapes.is_empty(), "F: jeder Knopf hat die Theme-Form (Radius 5, Rand 1) %s" % str(bad_shapes.slice(0, 6)))
	var tool_heights: Array = []
	for tool_id in ["setzen", "auswaehlen", "drehen", "loeschen", "boden", "hoehe"]:
		tool_heights.append(roundi((editor.get_node("UI/ToolBar/Margin/HBox/ToolButton_%s" % tool_id) as Control).size.y))
	var rail_heights: Array = []
	for window_id in ["bauteile", "karte", "marker", "auftrag", "pruefen"]:
		rail_heights.append(roundi(rail.get_button(window_id).size.y))
	var tools_equal: bool = tool_heights.all(func(h): return h == tool_heights[0])
	var rails_equal: bool = rail_heights.all(func(h): return h == rail_heights[0])
	_check(tools_equal and rails_equal, "F: Werkzeugknoepfe %s und Leistenknoepfe %s je gleich hoch" % [str(tool_heights), str(rail_heights)])
	rail.open_window("bauteile")


func _collect_visible_text_controls(node: Node, out: Array) -> void:
	if node is Window and node != root:
		return
	var control := node as Control
	if control != null and control.is_visible_in_tree() and not out.has(control):
		var has_text: bool = (control is Label and (control as Label).text != "") or (control is Button and (control as Button).text != "") or control is LineEdit or control is ItemList
		if has_text:
			out.append(control)
	for child in node.get_children():
		_collect_visible_text_controls(child, out)


# --- D2: festes Layout ------------------------------------------------------------------------------------------

func _check_locked_fixed_layout() -> void:
	var editor = EDITOR_SCENE.instantiate()
	editor.set("_palette_authoring_preferences_path", PREFS_SCRATCH)
	root.add_child(editor)
	await _settle(8)
	editor.call("_load_map", "res://maps/Ground_Mission01_32x32.json")
	await _settle(10)
	var fixed: bool = bool(editor.call("_is_fixed_authored_layout"))
	_check(fixed, "D2: Ground_Mission01 ist ein festes Layout")
	for tool_id in ["setzen", "loeschen", "boden", "hoehe"]:
		var button := editor.get_node("UI/ToolBar/Margin/HBox/ToolButton_%s" % tool_id) as Button
		_check(button.disabled and button.tooltip_text.contains("geschützt"), "D2: ToolButton_%s gesperrt mit Grund (%s)" % [tool_id, button.tooltip_text.substr(0, 40)])
	var select_button := editor.get_node("UI/ToolBar/Margin/HBox/ToolButton_auswaehlen") as Button
	_check(not select_button.disabled, "D2: Auswaehlen bleibt frei")
	var save_button := editor.get_node("UI/TopBar/Margin/HBox/SaveButton") as Button
	_check(not save_button.disabled, "D2: Speichern bleibt moeglich")
	var list := editor.get_node("UI/PalettePanel/Margin/VBox/TileTypeList") as ItemList
	var all_disabled: bool = list.item_count > 0
	for index in range(list.item_count):
		if not list.is_item_disabled(index):
			all_disabled = false
	_check(all_disabled, "D2: alle Kacheln gesperrt (%d)" % list.item_count)
	editor.queue_free()
	await process_frame


# --- G: Reiter und Suche -----------------------------------------------------------------------------------------

func _fold(text: String) -> String:
	var folded: String = text.strip_edges().to_lower()
	folded = folded.replace("ä", "a").replace("ö", "o").replace("ü", "u").replace("ß", "ss")
	return folded.replace("ae", "a").replace("oe", "o").replace("ue", "u")


func _list_ids(editor: Node) -> PackedStringArray:
	var list := editor.get_node("UI/PalettePanel/Margin/VBox/TileTypeList") as ItemList
	var ids := PackedStringArray()
	for index in range(list.item_count):
		ids.append(String(list.get_item_metadata(index)))
	return ids


func _same_set(a: PackedStringArray, b: PackedStringArray) -> bool:
	if a.size() != b.size():
		return false
	for item in a:
		if not b.has(item):
			return false
	return true


func _type_text(line: LineEdit, text: String) -> void:
	line.grab_focus()
	await process_frame
	for index in range(text.length()):
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.pressed = pressed
			event.unicode = text.unicode_at(index)
			event.keycode = KEY_NONE
			root.push_input(event)
			await process_frame


func _check_palette_filter() -> void:
	var editor = await _open_editor(Vector2i(16, 16))
	var catalog = load("res://scripts/terrain/terrain_tile_catalog.gd").call("load_from_file")
	var visible_by_group: Dictionary = {}
	var all_visible: PackedStringArray = PackedStringArray()
	for entry in catalog.get_all_types():
		if not bool(entry.get("palette_visible", true)) or String(entry.get("type_id", "")) == "frontier_scene_solid":
			continue
		var group_id: String = String(entry.get("palette_group", "")).to_lower()
		if not visible_by_group.has(group_id):
			visible_by_group[group_id] = PackedStringArray()
		var ids: PackedStringArray = visible_by_group[group_id]
		ids.append(String(entry.get("type_id", "")))
		visible_by_group[group_id] = ids
		all_visible.append(String(entry.get("type_id", "")))
	var tabs := editor.get_node("UI/PalettePanel/Margin/VBox/PaletteGroupTabs") as Container
	var all_button := tabs.get_node("PaletteGroup_all") as Button
	await _click_at(all_button.get_global_rect().get_center())
	_check(_same_set(_list_ids(editor), all_visible), "G: Alle zeigt die Gesamtzahl aus dem Katalog (%d)" % _list_ids(editor).size())
	for group_variant in catalog.get_palette_groups():
		var group_id: String = String(Dictionary(group_variant).get("group_id", "")).to_lower()
		var expected: PackedStringArray = visible_by_group.get(group_id, PackedStringArray())
		var button := tabs.get_node_or_null("PaletteGroup_%s" % group_id) as Button
		if expected.is_empty():
			_check(button == null, "G: leere Gruppe %s hat keinen Reiter" % group_id)
			continue
		_check(button != null, "G: Reiter %s vorhanden" % group_id)
		if button == null:
			continue
		await _click_at(button.get_global_rect().get_center())
		_check(_same_set(_list_ids(editor), expected), "G: Reiter %s zeigt %d Kacheln (erwartet %d)" % [group_id, _list_ids(editor).size(), expected.size()])
	# Suche ueber das echte Feld
	await _click_at(tabs.get_node("PaletteGroup_%s" % "deckung").get_global_rect().get_center())
	var tab_before: String = String(editor.get("_active_palette_group_id"))
	var search := editor.get_node("UI/PalettePanel/Margin/VBox/PaletteQuickFilterRow/PaletteSearchLineEdit") as LineEdit
	await _type_text(search, "kiste")
	_check(search.text == "kiste", "G: Tippen im Suchfeld erzeugt den Text (%s)" % search.text)
	var kiste_ids: PackedStringArray = _list_ids(editor)
	var kiste_ok: bool = kiste_ids.size() > 0
	for type_id in kiste_ids:
		var entry: Dictionary = Dictionary(catalog.get_type(type_id))
		var group_name: String = String(Dictionary(_group_entry(catalog, String(entry.get("palette_group", "")))).get("display_name", ""))
		var translated_name: String = String(load("res://scripts/editor/editor_bauteil_namen.gd").call("translate", String(entry.get("display_name", ""))))
		var hay: String = _fold("%s %s %s %s" % [type_id, String(entry.get("display_name", "")), translated_name, group_name])
		if not hay.contains("kiste"):
			kiste_ok = false
	_check(kiste_ok, "G: Suche 'kiste' findet %d Treffer, jeder mit 'kiste' in Kennung, Name oder Gruppe" % kiste_ids.size())
	var from_other_tab: bool = false
	for type_id in kiste_ids:
		if String(Dictionary(catalog.get_type(type_id)).get("palette_group", "")) != tab_before:
			from_other_tab = true
	_check(from_other_tab, "G: Suche laeuft ueber alle Gruppen (nicht nur %s)" % tab_before)
	search.text = ""
	search.text_changed.emit("")
	await _settle(2)
	_check(String(editor.get("_active_palette_group_id")) == tab_before and _same_set(_list_ids(editor), visible_by_group.get(tab_before, PackedStringArray())), "G: Leeren des Feldes bringt den Reiter %s zurueck" % tab_before)
	var results: Array = []
	for query in ["Gebäude", "gebaude", "gebaeude"]:
		search.text = query
		search.text_changed.emit(query)
		await _settle(2)
		results.append(_list_ids(editor))
	_check(results[0].size() > 0 and _same_set(results[0], results[1]) and _same_set(results[1], results[2]), "G: Gebäude, gebaude und gebaeude ergeben dieselbe Menge (%d)" % results[0].size())
	search.text = "xyzq"
	search.text_changed.emit("xyzq")
	await _settle(2)
	var no_hits := editor.get_node("UI/PalettePanel/Margin/VBox/PaletteNoHitsLabel") as Label
	_check(_list_ids(editor).is_empty() and no_hits.visible and no_hits.text == "Keine Treffer.", "G: xyzq ergibt keine Kacheln und den Hinweis")
	search.text = "Kiste"
	editor.call("set_palette_search_query_for_authoring", "Kiste")
	await _settle(2)
	_check(search.text == "Kiste", "G: Grossbuchstaben bleiben im Feld stehen (%s)" % search.text)
	search.text = ""
	search.text_changed.emit("")
	await _settle(2)
	# Favoritenfilter
	editor.call("set_palette_type_for_authoring", "glut_sandstone_04")
	editor.call("toggle_palette_favorite_for_authoring", "glut_sandstone_04")
	editor.call("set_palette_favorites_filter_enabled", true)
	await _settle(2)
	var fav_ids: PackedStringArray = _list_ids(editor)
	_check(fav_ids.has("glut_sandstone_04") and fav_ids.size() < all_visible.size(), "G: Favoritenfilter zeigt nur Favoriten und zuletzt benutzte (%d)" % fav_ids.size())
	editor.call("set_palette_favorites_filter_enabled", false)
	editor.queue_free()
	await process_frame


func _group_entry(catalog, group_id: String) -> Dictionary:
	for group_variant in catalog.get_palette_groups():
		if String(Dictionary(group_variant).get("group_id", "")).to_lower() == group_id:
			return Dictionary(group_variant)
	return {}


# --- H: Strg+Z und Strg+Y --------------------------------------------------------------------------------------

func _tile_state(editor: Node, grid: Vector2i) -> String:
	var tile = editor.get("_terrain_map_data").call("get_tile_at_grid", grid)
	return "%s|%s" % [String(tile.type_id), String(tile.object_type_id)]


func _paint_once(editor: Node, grid: Vector2i) -> void:
	var tile = editor.get("_terrain_map_data").call("get_tile_at_grid", grid)
	editor.call("begin_undo_transaction", "brush_stroke")
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", tile.world_position)
	editor.call("commit_undo_transaction")
	await _settle(2)


func _history_round(editor: Node, label: String, grid: Vector2i = Vector2i(4, 4)) -> void:
	var before: String = _tile_state(editor, grid)
	editor.call("set_palette_type_for_authoring", "glut_sandstone_04")
	await _paint_once(editor, grid)
	var painted: String = _tile_state(editor, grid)
	_check(painted != before, "H (%s): Kachel ist gesetzt (%s)" % [label, painted])
	var undo_button := editor.get_node("UI/TopBar/Margin/HBox/UndoButton") as Button
	var redo_button := editor.get_node("UI/TopBar/Margin/HBox/RedoButton") as Button
	_check(not undo_button.disabled and redo_button.disabled and redo_button.tooltip_text.begins_with("Nichts"), "H (%s): Rueckgaengig frei, Wiederholen gesperrt mit Grund" % label)
	await _press_key(KEY_Z, true)
	_check(_tile_state(editor, grid) == before, "H (%s): Strg+Z nimmt die Kachel zurueck" % label)
	_check(not redo_button.disabled, "H (%s): Wiederholen ist danach frei" % label)
	await _press_key(KEY_Y, true)
	_check(_tile_state(editor, grid) == painted, "H (%s): Strg+Y bringt sie zurueck" % label)
	await _press_key(KEY_Z, true)
	await _press_key(KEY_Z, true, true)
	_check(_tile_state(editor, grid) == painted, "H (%s): Strg+Umschalt+Z wiederholt ebenfalls" % label)
	await _click_at(undo_button.get_global_rect().get_center())
	_check(_tile_state(editor, grid) == before, "H (%s): Klick auf Rueckgaengig wirkt wie Strg+Z" % label)
	await _click_at(redo_button.get_global_rect().get_center())
	_check(_tile_state(editor, grid) == painted, "H (%s): Klick auf Wiederholen wirkt wie Strg+Y" % label)


func _check_undo_redo_keys() -> void:
	var editor = await _open_editor(Vector2i(16, 16))
	await _history_round(editor, "neue Hex-Karte")
	editor.queue_free()
	await process_frame
	# Eine Karte alter Bauart (ohne explizite Hex-Rampen), falls es eine freie gibt.
	var candidates: Array = ["res://maps/polisa_station.json", "res://maps/campaign_intro_base.json", "res://maps/station_outpost_64x64.json"]
	var legacy_done: bool = false
	for path in candidates:
		var legacy_editor = EDITOR_SCENE.instantiate()
		legacy_editor.set("_palette_authoring_preferences_path", PREFS_SCRATCH)
		root.add_child(legacy_editor)
		await _settle(8)
		legacy_editor.call("_load_map", path)
		await _settle(8)
		if not bool(legacy_editor.call("_uses_explicit_hex_terrain")) and not bool(legacy_editor.call("_is_fixed_authored_layout")):
			var legacy_tiles: Array = legacy_editor.get("_terrain_map_data").call("get_tiles")
			var legacy_grid: Vector2i = Vector2i(legacy_tiles[legacy_tiles.size() / 2].grid_position)
			await _history_round(legacy_editor, "alte Bauart %s" % String(path).get_file(), legacy_grid)
			_mess("H: Karte alter Bauart: %s" % path)
			legacy_done = true
			legacy_editor.queue_free()
			await process_frame
			break
		legacy_editor.queue_free()
		await process_frame
	if not legacy_done:
		_mess("H: keine freie Karte alter Bauart gefunden, nur Hex-Karte geprueft")


# --- I: nichts verschluckt -----------------------------------------------------------------------------------------

func _check_input_not_swallowed() -> void:
	var editor = await _open_editor(Vector2i(16, 16))
	var search := editor.get_node("UI/PalettePanel/Margin/VBox/PaletteQuickFilterRow/PaletteSearchLineEdit") as LineEdit
	# I2: Taste 1 im Suchfeld
	await _press_key(KEY_2)
	_check(String(editor.call("_get_active_authoring_tool")) == "select", "I2: Taste 2 ausserhalb des Feldes waehlt Auswaehlen")
	search.grab_focus()
	await process_frame
	var event_down := InputEventKey.new()
	event_down.pressed = true
	event_down.keycode = KEY_1
	event_down.physical_keycode = KEY_1
	event_down.unicode = 49
	root.push_input(event_down)
	await process_frame
	var event_up := InputEventKey.new()
	event_up.pressed = false
	event_up.keycode = KEY_1
	event_up.physical_keycode = KEY_1
	root.push_input(event_up)
	await process_frame
	_check(String(editor.call("_get_active_authoring_tool")) == "select" and search.text == "1", "I2: Taste 1 im Suchfeld wechselt das Werkzeug nicht und steht im Feld (%s)" % search.text)
	search.text = ""
	# I3: Strg+Z im Suchfeld aendert die Karte nicht
	search.release_focus()
	editor.call("set_palette_type_for_authoring", "glut_sandstone_04")
	await _paint_once(editor, Vector2i(5, 5))
	var depth_before: int = int(Dictionary(editor.call("get_undo_debug_snapshot")).get("undo_depth", -1))
	search.grab_focus()
	await process_frame
	await _press_key(KEY_Z, true)
	var depth_after: int = int(Dictionary(editor.call("get_undo_debug_snapshot")).get("undo_depth", -2))
	_check(depth_before == depth_after, "I3: Strg+Z im Suchfeld nimmt keine Kartenaenderung zurueck (%d -> %d)" % [depth_before, depth_after])
	# I4: Kamera-Tasten nicht beim Tippen
	var view = editor.call("_get_primary_3d_view")
	if view == null:
		_mess("I4: keine 3D-Ansicht, Kamerapruefung uebersprungen")
	else:
		var start: Vector2 = view.call("get_camera_focus_grid_position")
		search.grab_focus()
		await process_frame
		var w_down := InputEventKey.new()
		w_down.pressed = true
		w_down.keycode = KEY_W
		w_down.physical_keycode = KEY_W
		Input.parse_input_event(w_down)
		for _i in range(10):
			await process_frame
		var moved_while_typing: Vector2 = view.call("get_camera_focus_grid_position")
		var w_up := InputEventKey.new()
		w_up.pressed = false
		w_up.keycode = KEY_W
		w_up.physical_keycode = KEY_W
		Input.parse_input_event(w_up)
		await process_frame
		_check(moved_while_typing.distance_to(start) < 0.001, "I4: W im Suchfeld bewegt die Kamera nicht (%s -> %s)" % [str(start), str(moved_while_typing)])
		search.release_focus()
		await process_frame
		var free_start: Vector2 = view.call("get_camera_focus_grid_position")
		Input.parse_input_event(w_down)
		for _i in range(10):
			await process_frame
		var moved_free: Vector2 = view.call("get_camera_focus_grid_position")
		Input.parse_input_event(w_up)
		await process_frame
		_check(moved_free.distance_to(free_start) > 0.001, "I4: W ohne Fokus bewegt die Kamera (%s -> %s)" % [str(free_start), str(moved_free)])
	# Esc in Stufen
	var map_data = editor.get("_terrain_map_data")
	editor.call("set_authoring_tool", "select")
	editor.call("select_grid_for_authoring", Vector2i(2, 2))
	await _settle(2)
	editor.set("_building_move_id", "gebaeude_probe")
	await _press_key(KEY_ESCAPE)
	_check(String(editor.get("_building_move_id")).is_empty(), "I: Esc bricht einen laufenden Vorgang ab")
	_check(editor.get("_selected_grid_position") == Vector2i(2, 2), "I: nach dem Abbrechen bleibt die Auswahl (erste Stufe verbraucht Esc)")
	await _press_key(KEY_ESCAPE)
	_check(editor.get("_selected_grid_position") == Vector2i(-1, -1), "I: zweites Esc leert die Auswahl")
	_check(editor.call("_handle_escape_stages") == false, "I: Esc ohne Vorgang und ohne Auswahl wird nicht verbraucht (geht ans Spielmenue)")
	editor.queue_free()
	await process_frame


# --- J: Eigenschaftsfeld -----------------------------------------------------------------------------------------

class FakeProps:
	extends RefCounted
	var values: Dictionary = {"art": "a", "menge": 3, "gewicht": 1.5, "name": "x", "aktiv": false}
	var written: Array = []
	var accept: bool = true
	var with_unknown: bool = false

	func get_schema(_type_id: String) -> Array:
		var schema: Array = [
			{"key": "art", "label": "Art", "kind": "enum", "options": [{"value": "a", "label": "Alpha"}, {"value": "b", "label": "Beta"}], "default": "a"},
			{"key": "menge", "label": "Menge", "kind": "int", "min": 0, "max": 20, "default": 3},
			{"key": "gewicht", "label": "Gewicht", "kind": "float", "min": 0, "max": 9, "default": 1.5},
			{"key": "name", "label": "Name", "kind": "text", "default": "x"},
			{"key": "aktiv", "label": "Aktiv", "kind": "bool", "default": false},
		]
		if with_unknown:
			schema.append({"key": "farbe", "label": "Farbe", "kind": "farbe", "default": ""})
		return schema

	func read_values(_tile: Object) -> Dictionary:
		return values.duplicate()

	func write_value(_tile: Object, key: String, value) -> bool:
		written.append([key, value])
		if accept:
			values[key] = value
		return accept


func _check_object_panel() -> void:
	var editor = await _open_editor(Vector2i(16, 16))
	var vbox := editor.get_node("UI/ObjectPanel/Scroll/VBox") as VBoxContainer
	var hint := vbox.get_node("ObjectHint") as Label
	editor.call("select_grid_for_authoring", Vector2i(-1, -1))
	editor.call("_set_selected_grid_position", Vector2i(-1, -1))
	await _settle(3)
	var rotation_row := vbox.get_node("ObjectRotationRow") as Control
	var left := vbox.get_node("ObjectRotationRow/ObjectRotateLeftButton") as Button
	var height_spin := vbox.get_node("HeightRow/HeightSpinBox") as SpinBox
	_check(hint.visible and hint.text.contains("Nichts gewählt"), "J: nichts gewaehlt zeigt den Hinweis")
	_check(rotation_row.visible and left.disabled and left.tooltip_text.length() >= 8 and not height_spin.editable and height_spin.tooltip_text.length() >= 8, "J: Drehung und Hoehe sind gesperrt, mit Grund")
	editor.call("set_palette_type_for_authoring", "glut_sandstone_04")
	await _paint_once(editor, Vector2i(4, 4))
	editor.call("select_grid_for_authoring", Vector2i(4, 4))
	await _settle(4)
	var schema_box := vbox.get_node("SchemaFields") as VBoxContainer
	var details := vbox.get_node("DetailsBox") as Control
	_check(not hint.visible and rotation_row.visible and vbox.get_node("HeightRow").visible, "J: Feld gewaehlt zeigt Drehung und Hoehe")
	_check(schema_box.get_child_count() == 0 and not details.visible, "J: leeres Schema, nur Drehung und Hoehe; Kachel-Details eingeklappt")
	# Ersatzanbieter
	var fake := FakeProps.new()
	editor.call("set_object_property_provider_for_test", fake)
	await _settle(3)
	var expected_keys: Array = ["art", "menge", "gewicht", "name", "aktiv"]
	var rows_ok: bool = schema_box.get_child_count() == 5
	for key in expected_keys:
		if schema_box.get_node_or_null("SchemaRow_%s" % key) == null:
			rows_ok = false
	_check(rows_ok, "J: Ersatz-Schema ergibt fuenf Zeilen (%d)" % schema_box.get_child_count())
	var kinds_ok: bool = (schema_box.get_node("SchemaRow_art/SchemaInput_art") is OptionButton and schema_box.get_node("SchemaRow_menge/SchemaInput_menge") is SpinBox
		and schema_box.get_node("SchemaRow_gewicht/SchemaInput_gewicht") is SpinBox and schema_box.get_node("SchemaRow_name/SchemaInput_name") is LineEdit
		and schema_box.get_node("SchemaRow_aktiv/SchemaInput_aktiv") is CheckBox)
	_check(kinds_ok, "J: Eingabearten passen (enum, int, float, text, bool)")
	_check((schema_box.get_node("SchemaRow_menge/SchemaInput_menge") as SpinBox).value == 3.0 and (schema_box.get_node("SchemaRow_name/SchemaInput_name") as LineEdit).text == "x", "J: Startwerte kommen aus read_values")
	var undo_before: int = int(Dictionary(editor.call("get_undo_debug_snapshot")).get("undo_depth", 0))
	editor.set("_dirty", false)
	var option := schema_box.get_node("SchemaRow_art/SchemaInput_art") as OptionButton
	option.select(1)
	option.item_selected.emit(1)
	(schema_box.get_node("SchemaRow_menge/SchemaInput_menge") as SpinBox).value = 7
	(schema_box.get_node("SchemaRow_gewicht/SchemaInput_gewicht") as SpinBox).value = 2.5
	var line := schema_box.get_node("SchemaRow_name/SchemaInput_name") as LineEdit
	line.text = "neu"
	line.text_submitted.emit("neu")
	(schema_box.get_node("SchemaRow_aktiv/SchemaInput_aktiv") as CheckBox).button_pressed = true
	await _settle(2)
	var written_keys: Array = fake.written.map(func(pair): return pair[0])
	_check(written_keys == expected_keys, "J: jede Eingabe schrieb einmal die richtige Eigenschaft %s" % str(written_keys))
	_check(fake.written[0][1] == "b" and fake.written[1][1] == 7 and is_equal_approx(float(fake.written[2][1]), 2.5) and fake.written[3][1] == "neu" and fake.written[4][1] == true, "J: die Werte kamen richtig an")
	_check(bool(editor.get("_dirty")), "J: Karte ist danach geaendert")
	var undo_after: int = int(Dictionary(editor.call("get_undo_debug_snapshot")).get("undo_depth", 0))
	_check(undo_after == undo_before + 5, "J: Rueckgaengig-Tiefe waechst je Aenderung (%d -> %d)" % [undo_before, undo_after])
	fake.accept = false
	var spin := schema_box.get_node("SchemaRow_menge/SchemaInput_menge") as SpinBox
	spin.value = 11
	await _settle(2)
	var status := editor.get_node("UI/StatusBar/StatusLabel") as Label
	_check(spin.value == 7.0 and status.text.contains("Wert nicht übernommen."), "J: abgelehnter Wert springt zurueck, Statuszeile meldet es (%s)" % status.text)
	var unknown := FakeProps.new()
	unknown.with_unknown = true
	editor.call("set_object_property_provider_for_test", unknown)
	await _settle(3)
	_check(schema_box.get_child_count() == 6 and schema_box.get_node_or_null("SchemaRow_farbe") != null, "J: unbekannte Feldart ergibt eine Zeile ohne Absturz")
	editor.call("set_object_property_provider_for_test", null)
	editor.queue_free()
	await process_frame


# --- K: Vorschaubilder ----------------------------------------------------------------------------------------------

func _check_previews() -> void:
	var editor = await _open_editor(Vector2i(16, 16))
	var catalog = load("res://scripts/terrain/terrain_tile_catalog.gd").call("load_from_file")
	var allowed: PackedStringArray = PackedStringArray(["resource_wreck_solid", "glut_bridge_deck"])
	var bad: PackedStringArray = PackedStringArray()
	var checked_count: int = 0
	for entry in catalog.get_all_types():
		var type_id: String = String(entry.get("type_id", ""))
		if not bool(entry.get("palette_visible", true)) or type_id == "frontier_scene_solid":
			continue
		checked_count += 1
		var source: String = String(editor.call("get_palette_preview_source", type_id))
		var fine: bool = source == "catalog" or source == "rendered" or (source == "generated" and allowed.has(type_id))
		if not fine:
			bad.append("%s=%s" % [type_id, source])
	_check(bad.is_empty() and checked_count > 100, "K: jeder sichtbare Eintrag hat Katalog- oder Blender-Bild, ausser %s (%d geprueft) %s" % [str(allowed), checked_count, str(bad)])
	var dir := DirAccess.open("res://Assets/curated/editor_vorschau_20261128")
	var png_ok: bool = dir != null
	var png_count: int = 0
	if dir != null:
		for file_name in dir.get_files():
			if file_name.ends_with(".png"):
				png_count += 1
				var texture := load("res://Assets/curated/editor_vorschau_20261128/%s" % file_name) as Texture2D
				if texture == null or texture.get_width() != 256 or texture.get_height() != 256:
					png_ok = false
	_check(png_ok and png_count == 12, "K: zwoelf Vorschau-PNG laden als 256 x 256 (%d)" % png_count)
	editor.call("_on_palette_group_button_pressed", "all")
	await _settle(2)
	_mess("K: erstes Fuellen von 'Alle' (Gruppenwechsel, Bilder im Zwischenspeicher) in %d ms" % int(float(editor.call("get_last_palette_populate_usec")) / 1000.0))
	editor.queue_free()
	await process_frame


# --- L: Hauptmenue ----------------------------------------------------------------------------------------------

func _check_main_menu_button(resolution: Vector2i) -> void:
	# Das Hauptmenue ist fuer die Basis 1920 x 1080 gebaut (project.godot: canvas_items, expand). Ein echtes Fenster von 1280 x 720
	# zeigt es also mit logisch 1920 x 1080; logisch 1280 x 720 (Teil des Editor-Tests) kennt das Menue nicht (MESS unten).
	# Mausereignisse per push_input gelten in Fenster-Koordinaten; deshalb Fenster und Basis gleich setzen.
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _settle(12)
	await create_timer(1.5).timeout # Das Menue gleitet zeitgesteuert ein; Frames laufen kopflos schneller als die Zeit.
	await _settle(4)
	var editor_button := menu.find_child("EditorButton", true, false) as Button
	var buttons: Array = [editor_button, menu.get("_campaign_button"), menu.get("_free_play_button"), menu.find_child("SingleplayerButton", true, false)]
	var view: Rect2 = _view_rect()
	_check(editor_button != null and editor_button.is_visible_in_tree() and not editor_button.disabled and view.grow(0.5).encloses(editor_button.get_global_rect()), "L: EditorButton sichtbar, frei und ganz im Bild (Rechteck %s, Bild %s, sichtbar %s)" % [str(editor_button.get_global_rect()), str(view), str(editor_button.is_visible_in_tree())])
	_check(String(editor_button.get_meta("route", "")) == "res://scenes/editor/map_editor.tscn", "L: EditorButton fuehrt zum Karten-Editor")
	var all_hit: bool = true
	for point in _corner_points(_visible_rect_of(editor_button)):
		if not await _hover_hits(editor_button, point):
			all_hit = false
	_check(all_hit, "L: EditorButton ganz klickbar (Mitte und vier Ecken)")
	var same_size: bool = true
	for other in buttons:
		var other_button := other as Button
		if other_button == null or other_button == editor_button:
			continue
		if absf(other_button.size.x - editor_button.size.x) > 1.0 or absf(other_button.size.y - editor_button.size.y) > 1.0:
			same_size = false
			print("  ANDERE GROESSE: %s %s gegen %s" % [other_button.name, str(other_button.size), str(editor_button.size)])
	_check(same_size, "L: EditorButton gleich gross wie Kampagne, Freies Spiel und Gefecht (%s)" % str(editor_button.size))
	menu.queue_free()
	await process_frame
	# Zur Kenntnis: bei logisch 1280 x 720 ragt das Menue links aus dem Bild (nicht Teil von E3, main_menu_screen.gd bleibt unveraendert).
	root.size = resolution
	root.content_scale_size = resolution
	var narrow_menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(narrow_menu)
	await create_timer(1.5).timeout
	var narrow_button := narrow_menu.find_child("EditorButton", true, false) as Button
	_mess("L: Menue bei logisch %dx%d: EditorButton-Rechteck %s" % [resolution.x, resolution.y, str(narrow_button.get_global_rect()) if narrow_button != null else "-"])
	narrow_menu.queue_free()
	await process_frame


# --- F9: Hauptmenue-Knopf im Editor ---------------------------------------------------------------------------

func _check_hauptmenue_knopf() -> void:
	var editor = await _open_editor(Vector2i(16, 16))
	editor.call("set_main_menu_change_enabled_for_test", false)
	var button := editor.get_node("UI/TopBar/Margin/HBox/HauptmenuButton") as Button
	_check(button != null and button.visible and not button.disabled, "F9: Knopf Hauptmenue in der Kopfzeile")
	await _click_at(button.get_global_rect().get_center())
	_check(int(editor.call("get_main_menu_request_count")) == 1, "F9: ohne Aenderung geht der Klick direkt ins Hauptmenue")
	editor.call("_mark_dirty", true)
	await _click_at(button.get_global_rect().get_center())
	var dialog := editor.get_node("UI/DirtyConfirmDialog") as ConfirmationDialog
	_check(int(editor.call("get_main_menu_request_count")) == 1 and dialog.visible, "F9: bei ungespeicherter Karte kommt die Rueckfrage")
	dialog.get_ok_button().pressed.emit()
	await _settle(2)
	_check(int(editor.call("get_main_menu_request_count")) == 2, "F9: Fortfahren geht danach ins Hauptmenue")
	editor.queue_free()
	await process_frame

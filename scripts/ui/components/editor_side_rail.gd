class_name EditorSideRail
extends PanelContainer
## Einklappbare Leiste links im Karten-Editor. Hoechstens ein eingetragenes Fenster ist offen.
## Mehrere Eintraege duerfen dasselbe Control als Traeger teilen (z. B. das PropertyPanel fuer Karte, Marker, Auftrag, Pruefen);
## sichtbar ist ein Traeger nur, solange einer seiner Eintraege offen ist.
## Eingeklappt ist die Leiste 52 breit mit Knoepfen 44 x 44; die Beschriftung steht dann im Tooltip.

signal layout_changed
signal window_opened(id: String)
signal window_closed

const ICONS: GDScript = preload("res://scripts/ui/editor_tool_icons.gd")
const UI_LOCK: GDScript = preload("res://scripts/ui/ui_lock.gd")
const WIDTH_COLLAPSED: float = 52.0
const WIDTH_EXPANDED: float = 176.0
const BUTTON_HEIGHT: float = 44.0
const BUTTON_COLLAPSED_WIDTH: float = 44.0
const BUTTON_EXPANDED_WIDTH: float = 168.0

var _entries: Array = []
var _open_id: String = ""
var _collapsed: bool = false
var _built: bool = false
var _group: ButtonGroup = ButtonGroup.new()
var _toggle_button: Button = null
var _button_box: VBoxContainer = null


func _ready() -> void:
	_ensure_built()
	_refresh_layout_state()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_group.allow_unpress = true
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	add_child(margin)
	var box := VBoxContainer.new()
	box.name = "VBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	margin.add_child(box)
	_toggle_button = Button.new()
	_toggle_button.name = "ToggleRail"
	_toggle_button.focus_mode = Control.FOCUS_NONE
	_toggle_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_toggle_button.pressed.connect(_on_toggle_pressed)
	box.add_child(_toggle_button)
	_button_box = VBoxContainer.new()
	_button_box.name = "Buttons"
	_button_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button_box.add_theme_constant_override("separation", 4)
	box.add_child(_button_box)


func add_window(id: String, label: String, icon_key: String, window: Control, tip: String = "") -> bool:
	_ensure_built()
	var normalized_id: String = id.strip_edges().to_lower()
	if normalized_id.is_empty() or window == null or has_window(normalized_id):
		return false
	var button := Button.new()
	button.name = "RailButton_%s" % normalized_id
	button.toggle_mode = true
	button.button_group = _group
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.icon = ICONS.get_icon(icon_key)
	button.set_meta("rail_window_id", normalized_id)
	button.pressed.connect(toggle_window.bind(normalized_id))
	_button_box.add_child(button)
	_entries.append({
		"id": normalized_id,
		"label": label,
		"icon": icon_key,
		"tip": tip,
		"window": window,
		"button": button,
	})
	window.visible = false
	_refresh_layout_state()
	return true


func has_window(id: String) -> bool:
	return _find_entry(id.strip_edges().to_lower()) >= 0


func get_window_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for entry in _entries:
		ids.append(String(Dictionary(entry).get("id", "")))
	return ids


func get_button(id: String) -> Button:
	var index: int = _find_entry(id.strip_edges().to_lower())
	if index < 0:
		return null
	return Dictionary(_entries[index]).get("button") as Button


func get_toggle_button() -> Button:
	_ensure_built()
	return _toggle_button


func get_window_control(id: String) -> Control:
	var index: int = _find_entry(id.strip_edges().to_lower())
	if index < 0:
		return null
	return Dictionary(_entries[index]).get("window") as Control


func get_open_window_id() -> String:
	return _open_id


func is_window_open() -> bool:
	return not _open_id.is_empty()


## Anzahl verschiedener Fenster-Traeger, die gerade sichtbar sind.
func get_visible_window_count() -> int:
	var seen: Array = []
	for entry in _entries:
		var window := Dictionary(entry).get("window") as Control
		if window != null and window.visible and not seen.has(window):
			seen.append(window)
	return seen.size()


func open_window(id: String) -> bool:
	var normalized_id: String = id.strip_edges().to_lower()
	if _find_entry(normalized_id) < 0:
		return false
	if _open_id == normalized_id:
		_apply_state()
		return true
	_open_id = normalized_id
	_apply_state()
	window_opened.emit(normalized_id)
	layout_changed.emit()
	return true


func close_window() -> void:
	if _open_id.is_empty():
		return
	_open_id = ""
	_apply_state()
	window_closed.emit()
	layout_changed.emit()


func toggle_window(id: String) -> void:
	var normalized_id: String = id.strip_edges().to_lower()
	if _open_id == normalized_id:
		close_window()
	else:
		open_window(normalized_id)


func set_collapsed(collapsed: bool) -> void:
	_ensure_built()
	if _collapsed == collapsed:
		_refresh_layout_state()
		return
	_collapsed = collapsed
	_refresh_layout_state()
	layout_changed.emit()


func is_collapsed() -> bool:
	return _collapsed


func get_rail_width() -> float:
	return WIDTH_COLLAPSED if _collapsed else WIDTH_EXPANDED


func _on_toggle_pressed() -> void:
	set_collapsed(not _collapsed)


func _find_entry(id: String) -> int:
	for index in range(_entries.size()):
		if String(Dictionary(_entries[index]).get("id", "")) == id:
			return index
	return -1


func _apply_state() -> void:
	var open_control: Control = null
	if not _open_id.is_empty():
		open_control = get_window_control(_open_id)
	for entry in _entries:
		var entry_dict: Dictionary = entry
		var window := entry_dict.get("window") as Control
		if window != null:
			window.visible = window == open_control
		var button := entry_dict.get("button") as Button
		if button != null:
			button.set_pressed_no_signal(String(entry_dict.get("id", "")) == _open_id)


func _refresh_layout_state() -> void:
	_ensure_built()
	custom_minimum_size.x = get_rail_width()
	_toggle_button.icon = ICONS.get_icon("nav_expand" if _collapsed else "nav_collapse")
	_toggle_button.text = "" if _collapsed else "Einklappen"
	_toggle_button.custom_minimum_size = Vector2(BUTTON_COLLAPSED_WIDTH if _collapsed else BUTTON_EXPANDED_WIDTH, BUTTON_HEIGHT)
	UI_LOCK.set_normal_tip(_toggle_button, "Leiste ausklappen" if _collapsed else "Leiste einklappen")
	for entry in _entries:
		var entry_dict: Dictionary = entry
		var button := entry_dict.get("button") as Button
		if button == null:
			continue
		var label: String = String(entry_dict.get("label", ""))
		var tip: String = String(entry_dict.get("tip", ""))
		button.text = "" if _collapsed else label
		button.custom_minimum_size = Vector2(BUTTON_COLLAPSED_WIDTH if _collapsed else BUTTON_EXPANDED_WIDTH, BUTTON_HEIGHT)
		UI_LOCK.set_normal_tip(button, label if tip.is_empty() else "%s: %s" % [label, tip])
	_apply_state()

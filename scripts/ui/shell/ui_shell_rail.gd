class_name UiShellRail
extends PanelContainer
## Leiste links (Paket O5a): Einträge mit Icon, Name und Abzeichen. Eingeklappt 48 px (nur Icons, Tooltip mit Namen),
## ausgeklappt 208 px. Umschalten über den Knopf oben (Icons nav_collapse / nav_expand).
##
## add_entry(id, icon, label, badge := "")   set_badge(id, text)   set_active(id)   Signal entry_pressed(id).
## Auswahl = Amber-Streifen am linken Rand plus hellere Fläche, nie ein Vollrahmen. set_active ruft kein entry_pressed auf.
## Zustand eingeklappt/ausgeklappt ist GETEILT (static var): jede neue UiShellRail-Instanz übernimmt ihn, auch beim Wechsel
## der Ansicht. Er gilt, solange das Spiel läuft (wird nicht auf Platte gespeichert).
## Abzeichen: Zahl oder kurzes Wort (FONT_16, wie die Marken aus O2). Eingeklappt zeigt ein kleiner Punkt am Icon, dass es eines gibt.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const NAV_ICONS: GDScript = preload("res://scripts/ui/homebase_navigation_icons.gd")

signal entry_pressed(id: String)
signal collapsed_changed(collapsed: bool)

const WIDTH_COLLAPSED: int = 48
const WIDTH_EXPANDED: int = 208
const ICON_SIZE: int = 24
const MARKER_WIDTH: int = 4
const DOT_SIZE: int = 8

## Geteilter Zustand aller Leisten (auch künftiger Instanzen).
static var shared_collapsed: bool = false

var _collapsed: bool = false
var _order: Array[String] = []
var _entries: Dictionary = {}
var _active_id: String = ""
var _toggle: Button
var _list: VBoxContainer


func _init() -> void:
	name = "UiShellRail"
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_theme_stylebox_override("panel", STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_4, UiTokens.SPACE_4, UiTokens.SPACE_4, UiTokens.SPACE_4)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_toggle = Button.new()
	_toggle.name = "Umschalter"
	_toggle.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	STYLE.style_button(_toggle, UiTokens.SURFACE_1, UiTokens.SURFACE_1, Vector4.ZERO)
	_toggle.pressed.connect(toggle_collapsed)
	column.add_child(_toggle)
	_list = VBoxContainer.new()
	_list.name = "Eintraege"
	_list.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_list)
	_collapsed = shared_collapsed
	_apply_state()


func add_entry(id: String, icon: Texture2D, label: String, badge: String = "") -> void:
	if _entries.has(id):
		return
	var button := Button.new()
	button.name = "Eintrag_" + id
	button.custom_minimum_size = Vector2(0, UiTokens.H_PRIMARY)
	STYLE.style_button(button, UiTokens.SURFACE_1, UiTokens.SURFACE_1, Vector4.ZERO)
	button.pressed.connect(func() -> void: _on_entry_pressed(id))
	var marker := ColorRect.new()
	marker.name = "Marke"
	marker.color = UiTokens.AMBER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	marker.offset_right = MARKER_WIDTH
	marker.visible = false
	button.add_child(marker)
	var row := HBoxContainer.new()
	row.name = "Inhalt"
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(row)
	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.texture = icon
	icon_rect.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon_rect)
	var name_label: Label = STYLE.label(label, UiTokens.FONT_16, UiTokens.TEXT, true)
	name_label.name = "Name"
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	var badge_label: Label = STYLE.label(badge, UiTokens.FONT_16, UiTokens.TEXT, true)
	badge_label.name = "Abzeichen"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.custom_minimum_size = Vector2(0, UiTokens.H_COMPACT)
	badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_label.add_theme_stylebox_override("normal", STYLE.box(UiTokens.SURFACE_3, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_8, 0, UiTokens.SPACE_8, 0), UiTokens.RADIUS_CHIP))
	row.add_child(badge_label)
	var dot := ColorRect.new()
	dot.name = "Punkt"
	dot.color = UiTokens.TEAL
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.anchor_left = 1.0
	dot.anchor_right = 1.0
	dot.offset_left = -(DOT_SIZE + UiTokens.SPACE_4 + 2)
	dot.offset_right = -(UiTokens.SPACE_4 + 2)
	dot.offset_top = UiTokens.SPACE_4 + 2
	dot.offset_bottom = UiTokens.SPACE_4 + 2 + DOT_SIZE
	button.add_child(dot)
	_list.add_child(button)
	_order.append(id)
	_entries[id] = {"button": button, "marker": marker, "row": row, "name": name_label, "badge": badge_label, "dot": dot, "label": label, "badge_text": badge}
	_apply_state()


func set_badge(id: String, text: String) -> void:
	if not _entries.has(id):
		return
	(_entries[id] as Dictionary)["badge_text"] = text
	_apply_state()


func badge_text(id: String) -> String:
	return String((_entries.get(id, {}) as Dictionary).get("badge_text", ""))


## Markiert genau einen Eintrag (leer oder unbekannt = keiner).
func set_active(id: String) -> void:
	_active_id = id if _entries.has(id) else ""
	_apply_state()


func active_id() -> String:
	return _active_id


## Ist der Eintrag markiert? (Amber-Streifen sichtbar)
func is_marked(id: String) -> bool:
	if not _entries.has(id):
		return false
	var entry: Dictionary = _entries[id]
	return (entry["marker"] as ColorRect).visible


func entry_ids() -> Array[String]:
	return _order.duplicate()


func entry_button(id: String) -> Button:
	if not _entries.has(id):
		return null
	var entry: Dictionary = _entries[id]
	return entry["button"] as Button


func is_collapsed() -> bool:
	return _collapsed


func current_width() -> int:
	return WIDTH_COLLAPSED if _collapsed else WIDTH_EXPANDED


func set_collapsed(collapsed: bool) -> void:
	shared_collapsed = collapsed
	if collapsed == _collapsed:
		return
	_collapsed = collapsed
	_apply_state()
	collapsed_changed.emit(collapsed)


func toggle_collapsed() -> void:
	set_collapsed(not _collapsed)


func _on_entry_pressed(id: String) -> void:
	UiSound.play(UiSound.KLICK, self)
	entry_pressed.emit(id)


func _apply_state() -> void:
	custom_minimum_size = Vector2(current_width(), 0)
	if _toggle != null:
		_toggle.icon = NAV_ICONS.get_icon("nav_collapse" if not _collapsed else "nav_expand")
		_toggle.text = "" if _collapsed else "Einklappen"
		_toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if _collapsed else HORIZONTAL_ALIGNMENT_LEFT
		_toggle.tooltip_text = "Leiste ausklappen" if _collapsed else ""
	for id: String in _order:
		var entry: Dictionary = _entries[id]
		var button: Button = entry["button"]
		var has_badge: bool = not String(entry["badge_text"]).is_empty()
		var active: bool = id == _active_id
		(entry["marker"] as ColorRect).visible = active
		(entry["name"] as Label).visible = not _collapsed
		var badge_label := entry["badge"] as Label
		badge_label.text = String(entry["badge_text"])
		badge_label.visible = has_badge and not _collapsed
		(entry["dot"] as ColorRect).visible = has_badge and _collapsed
		var row := entry["row"] as HBoxContainer
		row.alignment = BoxContainer.ALIGNMENT_CENTER if _collapsed else BoxContainer.ALIGNMENT_BEGIN
		row.offset_left = 0 if _collapsed else UiTokens.SPACE_12
		row.offset_right = 0 if _collapsed else -UiTokens.SPACE_8
		var tip: String = String(entry["label"])
		if has_badge:
			tip += " (%s)" % String(entry["badge_text"])
		button.tooltip_text = tip if _collapsed else ""
		var fill: Color = UiTokens.SURFACE_3 if active else UiTokens.SURFACE_1
		var border: Color = UiTokens.LINE if active else UiTokens.SURFACE_1
		STYLE.style_button(button, fill, border, Vector4.ZERO)
	reset_size()

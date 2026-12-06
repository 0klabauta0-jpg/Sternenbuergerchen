class_name UiShellRail
extends PanelContainer
## Leiste links (Paket O5a, an Entwurf E1 angepasst in O5a-2): Grund INK, Einträge als Knöpfe mit Rand, einfarbige Strichzeichen.
## Eingeklappt 48 breit (je Eintrag 36 x 36, nur Zeichen, Tooltip mit Namen), ausgeklappt 208 breit.
##
## add_entry(id, icon, label, badge := "", parent_id := "", new_group := false)
##   icon        Texture2D (z. B. UiShellIcons.get_icon("base")); die Farbe setzt die Leiste über modulate.
##   parent_id   macht den Eintrag zum Unterpunkt (16 eingerückt, sonst gleich).
##   new_group   setzt 12 zusätzlichen Abstand davor (zu den 4 Abstand zwischen Einträgen).
##   full_color  farbiges Icon (CommandIconSet): nicht umfärben, aktiv voll, sonst 72 % deckend. Vorbereitet für die
##               gerenderten Icons; die Leiste bleibt beim Strich, bis Karte, Reichweite und Auge vorliegen (UI_BAUKASTEN, 2c).
## set_badge(id, text)   set_label(id, text)   set_active(id)   Signale entry_pressed(id), collapsed_changed(collapsed).
## Aktiv = Grund SURFACE_3, Rand AMBER, Schrift TEXT; sonst Grund SURFACE_1, Rand LINE, Schrift und Zeichen TEXT_MUTED.
## Kein Streifen, kein Vollrahmen in Amber außer dem Rand des aktiven Eintrags. set_active ruft kein entry_pressed auf.
## "Einklappen" steht als letzter Eintrag unten; eingeklappt zeigt der Knopf nur das Doppelpfeil-Zeichen.
## Zustand eingeklappt/ausgeklappt ist GETEILT (static var): jede neue UiShellRail-Instanz übernimmt ihn, auch beim Wechsel
## der Ansicht. Er gilt, solange das Spiel läuft (wird nicht auf Platte gespeichert).
## Abzeichen: Zahl oder kurzes Wort, Marke 18 hoch, Grund TEAL, Schrift INK. Eingeklappt zeigt ein kleiner Punkt, dass es eines gibt.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")

signal entry_pressed(id: String)
signal collapsed_changed(collapsed: bool)

const WIDTH_COLLAPSED: int = 48
const WIDTH_EXPANDED: int = 208
const PAD: int = UiTokens.SPACE_8
const GAP: int = UiTokens.SPACE_4
const GROUP_GAP: int = UiTokens.SPACE_12
const ENTRY_H: int = UiTokens.H_NORMAL
const INDENT: int = UiTokens.SPACE_16
const ICON_SIZE: int = 20
const BADGE_H: int = 18
const DOT_SIZE: int = 8
const TOGGLE_H: int = UiTokens.H_COMPACT
const TOGGLE_ICON: int = 16
## Innenabstand des Eintrags (Zeichen links, Marke rechts) und Abstand Zeichen zu Wort.
const ENTRY_PAD: int = 10

## Geteilter Zustand aller Leisten (auch künftiger Instanzen).
static var shared_collapsed: bool = false

var _collapsed: bool = false
var _order: Array[String] = []
var _entries: Dictionary = {}
var _active_id: String = ""
var _toggle: Button
var _list: VBoxContainer


## Farbige Icons (full_color) im Ruhezustand: gedaempft ueber Deckkraft statt Umfaerben.
const FULL_COLOR_IDLE_ALPHA: float = 0.72

func _init() -> void:
	name = "UiShellRail"
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_list = VBoxContainer.new()
	_list.name = "Eintraege"
	_list.add_theme_constant_override("separation", GAP)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_list)
	_toggle = STYLE.icon_button("einklappen", Vector2(0, TOGGLE_H), TOGGLE_ICON, UiTokens.TEXT_MUTED)
	_toggle.name = "Umschalter"
	_toggle.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	_toggle.add_theme_color_override("font_hover_color", UiTokens.TEXT_MUTED)
	_toggle.add_theme_color_override("font_pressed_color", UiTokens.TEXT_MUTED)
	_toggle.pressed.connect(toggle_collapsed)
	column.add_child(_toggle)
	_collapsed = shared_collapsed
	_apply_state()


func add_entry(id: String, icon: Texture2D, label: String, badge: String = "", parent_id: String = "", new_group: bool = false, full_color: bool = false) -> void:
	if _entries.has(id):
		return
	var wrapper := MarginContainer.new()
	wrapper.name = "Zeile_" + id
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_theme_constant_override("margin_top", GROUP_GAP if new_group else 0)
	var button := Button.new()
	button.name = "Eintrag_" + id
	button.custom_minimum_size = Vector2(0, ENTRY_H)
	button.pressed.connect(func() -> void: _on_entry_pressed(id))
	wrapper.add_child(button)
	var row := HBoxContainer.new()
	row.name = "Inhalt"
	row.add_theme_constant_override("separation", ENTRY_PAD)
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
	var name_label: Label = STYLE.label(label, UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	name_label.name = "Name"
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	var badge_label: Label = STYLE.label(badge, UiTokens.FONT_16, UiTokens.INK, true)
	badge_label.name = "Abzeichen"
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.custom_minimum_size = Vector2(BADGE_H, BADGE_H)
	badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_label.add_theme_stylebox_override("normal", STYLE.box(UiTokens.TEAL, UiTokens.TEAL, 0, Vector4(UiTokens.SPACE_4, 0, UiTokens.SPACE_4, 0), UiTokens.RADIUS_CHIP))
	row.add_child(badge_label)
	var dot := ColorRect.new()
	dot.name = "Punkt"
	dot.color = UiTokens.TEAL
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.anchor_left = 1.0
	dot.anchor_right = 1.0
	dot.offset_left = -(DOT_SIZE + UiTokens.SPACE_4)
	dot.offset_right = -UiTokens.SPACE_4
	dot.offset_top = UiTokens.SPACE_4
	dot.offset_bottom = UiTokens.SPACE_4 + DOT_SIZE
	button.add_child(dot)
	_list.add_child(wrapper)
	_order.append(id)
	_entries[id] = {"wrapper": wrapper, "button": button, "row": row, "icon": icon_rect, "name": name_label, "badge": badge_label, "dot": dot,
		"label": label, "badge_text": badge, "parent": parent_id, "group": new_group, "full_color": full_color}
	_apply_state()


func set_badge(id: String, text: String) -> void:
	if not _entries.has(id):
		return
	(_entries[id] as Dictionary)["badge_text"] = text
	_apply_state()


## Name eines Eintrags aendern (Label und eingeklappter Hinweis); gleicher Text = nichts.
func set_label(id: String, text: String) -> void:
	if not _entries.has(id) or String((_entries[id] as Dictionary)["label"]) == text:
		return
	(_entries[id] as Dictionary)["label"] = text
	((_entries[id] as Dictionary)["name"] as Label).text = text
	_apply_state()


func badge_text(id: String) -> String:
	return String((_entries.get(id, {}) as Dictionary).get("badge_text", ""))


## Markiert genau einen Eintrag (leer oder unbekannt = keiner).
func set_active(id: String) -> void:
	_active_id = id if _entries.has(id) else ""
	_apply_state()


func active_id() -> String:
	return _active_id


## Ist der Eintrag als aktiv markiert? (Grund SURFACE_3, Rand AMBER)
func is_marked(id: String) -> bool:
	return not id.is_empty() and id == _active_id


func entry_ids() -> Array[String]:
	return _order.duplicate()


func entry_button(id: String) -> Button:
	if not _entries.has(id):
		return null
	var entry: Dictionary = _entries[id]
	return entry["button"] as Button


## Kennung des Elternpunkts ("" = Hauptpunkt).
func parent_of(id: String) -> String:
	return String((_entries.get(id, {}) as Dictionary).get("parent", ""))


## Der Knopf "Einklappen" / "Ausklappen" unten.
func toggle_button() -> Button:
	return _toggle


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
	var side: int = (WIDTH_COLLAPSED - ENTRY_H) / 2 if _collapsed else PAD
	add_theme_stylebox_override("panel", STYLE.box(UiTokens.INK, UiTokens.INK, 0, Vector4(side, PAD, side, PAD)))
	if _toggle != null:
		_toggle.icon = ICONS.get_icon("ausklappen" if _collapsed else "einklappen")
		_toggle.text = "" if _collapsed else "Einklappen"
		_toggle.alignment = HORIZONTAL_ALIGNMENT_CENTER if _collapsed else HORIZONTAL_ALIGNMENT_LEFT
		_toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if _collapsed else HORIZONTAL_ALIGNMENT_LEFT
		_toggle.tooltip_text = "Leiste ausklappen" if _collapsed else ""
		_toggle.custom_minimum_size = Vector2(ENTRY_H if _collapsed else 0, TOGGLE_H)
		_toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _collapsed else Control.SIZE_EXPAND_FILL
	for id: String in _order:
		var entry: Dictionary = _entries[id]
		var button: Button = entry["button"]
		var has_badge: bool = not String(entry["badge_text"]).is_empty()
		var active: bool = id == _active_id
		var sub: bool = not String(entry["parent"]).is_empty()
		var wrapper := entry["wrapper"] as MarginContainer
		wrapper.add_theme_constant_override("margin_left", INDENT if (sub and not _collapsed) else 0)
		button.custom_minimum_size = Vector2(ENTRY_H if _collapsed else 0, ENTRY_H)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if _collapsed else Control.SIZE_EXPAND_FILL
		(entry["name"] as Label).visible = not _collapsed
		(entry["name"] as Label).add_theme_color_override("font_color", UiTokens.TEXT if active else UiTokens.TEXT_MUTED)
		if bool(entry.get("full_color", false)):
			(entry["icon"] as TextureRect).modulate = Color.WHITE if active else Color(1, 1, 1, FULL_COLOR_IDLE_ALPHA)
		else:
			(entry["icon"] as TextureRect).modulate = UiTokens.TEXT if active else UiTokens.TEXT_MUTED
		var badge_label := entry["badge"] as Label
		badge_label.text = String(entry["badge_text"])
		badge_label.visible = has_badge and not _collapsed
		(entry["dot"] as ColorRect).visible = has_badge and _collapsed
		var row := entry["row"] as HBoxContainer
		row.alignment = BoxContainer.ALIGNMENT_CENTER if _collapsed else BoxContainer.ALIGNMENT_BEGIN
		row.offset_left = 0 if _collapsed else ENTRY_PAD
		row.offset_right = 0 if _collapsed else -ENTRY_PAD
		var tip: String = String(entry["label"])
		if has_badge:
			tip += " (%s)" % String(entry["badge_text"])
		button.tooltip_text = tip if _collapsed else ""
		_style_entry(button, active)
	# In einem Container ordnet der Elternknoten die Größe (volle Höhe, Breite nach Mindestbreite); sonst schrumpfen wir selbst.
	if not (get_parent() is Container):
		reset_size()


## Ruhe: SURFACE_1 mit Rand LINE. Aktiv: SURFACE_3 mit Rand AMBER (auch beim Überfahren). Überfahren: SURFACE_3, Rand TEXT_DISABLED.
func _style_entry(button: Button, active: bool) -> void:
	STYLE.style_button(button, UiTokens.SURFACE_3 if active else UiTokens.SURFACE_1, UiTokens.AMBER if active else UiTokens.LINE, Vector4.ZERO)
	if active:
		button.add_theme_stylebox_override("hover", STYLE.box(UiTokens.SURFACE_3, UiTokens.AMBER, 1, Vector4.ZERO))

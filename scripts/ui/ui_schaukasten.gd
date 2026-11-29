class_name UiSchaukasten
extends Control
## UI-Schaukasten (Paket O2): alle Bausteine der Oberfläche auf einem Bild, 1920x1080.
## Baut alles im Code, in keinem Menü verlinkt. Nur Werte aus UiTokens und den drei Theme-Dateien.
## Zustände (überfahren, gedrückt, gesperrt) sind statisch nachgestellt: die passende StyleBox der Theme-Variante
## wird direkt als "normal" gesetzt.

const TUI: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const SMT: GDScript = preload("res://scripts/ui/smart_mobile_theme.gd")
const BMS: GDScript = preload("res://scripts/ui/base_management_skin.gd")
const HATCH: GDScript = preload("res://scripts/ui/components/hatched_slot_background.gd")
const CORNERS: GDScript = preload("res://scripts/ui/components/ui_selection_corners.gd")

const MARGIN: int = 24
const COLUMN_W: int = 608
const CARD_W: int = 192
const CARD_H: int = 112
const SEL_H: int = 100
const SLOT_W: int = 104
const SLOT_H: int = 96
## Abstand zwischen Gruppen: SPACE_24 + SPACE_16.
const GROUP_GAP: int = UiTokens.SPACE_24 + UiTokens.SPACE_16
const PAD: int = UiTokens.SPACE_16


## O3: true (vor add_child setzen) = statt der Bausteine die Bewegungstafel zeigen (Anfang, Mitte, Ende je Bewegung).
## Standard false: die bisherige Seite bleibt unverändert.
var motion_only: bool = false
## O5a: true (vor add_child setzen) = statt der Bausteine die Rahmen-Tafel zeigen (Entwurf E1: Zustände e1a und e1b, O5a-2).
var shell_only: bool = false

const SHELL_HEADER: GDScript = preload("res://scripts/ui/shell/ui_shell_header.gd")
const SHELL_RAIL: GDScript = preload("res://scripts/ui/shell/ui_shell_rail.gd")
const SHELL_DRAWER: GDScript = preload("res://scripts/ui/shell/ui_shell_drawer.gd")
const SHELL_BAND: GDScript = preload("res://scripts/ui/shell/ui_shell_band.gd")
const SHELL_PEOPLE: GDScript = preload("res://scripts/ui/shell/ui_shell_people.gd")
const SHELL_SIDE: GDScript = preload("res://scripts/ui/shell/ui_shell_side.gd")
const SHELL_ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")
const SHELL_STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const SHELL_DEVICE_W: int = 520
const SHELL_BAND_H: int = 120

var _shell_header: Control = null
var _shell_rail: Control = null
var _shell_drawer: Control = null
var _shell_stage: Control = null
var _shell_side: Control = null
var _shell_people: Control = null
var _shell_band: Control = null
var _shell_device: Control = null
var _shell_device_extras: Array[Control] = []
var _shell_state: String = ""


func _ready() -> void:
	theme = TUI.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if motion_only:
		_build_motion_board()
		return
	if shell_only:
		_build_shell_board()
		return
	var background := ColorRect.new()
	background.color = UiTokens.INK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_24)
	row.position = Vector2(MARGIN, MARGIN)
	row.size = Vector2(1920 - 2 * MARGIN, 1080 - MARGIN - 40)
	add_child(row)
	var col1 := _column(row)
	var col2 := _column(row)
	var col3 := _column(row)
	_group_buttons(col1)
	_group_cards(col1)
	_group_slots(col1)
	_group_list_parts(col2)
	_group_selection(col2)
	_group_surfaces(col3)


# ---------------------------------------------------------------- Bausteine

func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(COLUMN_W, 0)
	column.add_theme_constant_override("separation", GROUP_GAP)
	parent.add_child(column)
	return column


func _group(parent: Control, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTokens.SPACE_12)
	parent.add_child(box)
	var heading := _label(title.to_upper(), UiTokens.FONT_20, UiTokens.TEXT_MUTED, true)
	box.add_child(heading)
	var rule := ColorRect.new()
	rule.color = UiTokens.LINE
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	return box


func _label(text: String, font_size: int, color: Color, heading: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD) if heading else UiTokens.font_body(UiTokens.WEIGHT_REGULAR))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _hbox(parent: Control, separation: int = UiTokens.SPACE_8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


func _spacer_cell(width: float, height: float) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(width, height)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cell


## Knopf in der Sicht-Fläche; state = normal | hover | pressed | disabled | primary.
## Überfahren: eine Stufe hellere Fläche, hellerer Rand, kein Amber. Gedrückt: dunklere Fläche, Rand wie normal, Text 1 px tiefer.
func _button(text: String, height: int, state: String, width: float = 140.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, height)
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.focus_mode = Control.FOCUS_NONE
	TUI.style_command_button(button, "accent" if state == "primary" else "neutral")
	if state == "hover":
		button.add_theme_stylebox_override("normal", _flat(UiTokens.SURFACE_3, UiTokens.TEXT_DISABLED, 1, 5))
	elif state == "pressed":
		var pressed := _flat(UiTokens.INK, UiTokens.LINE, 1, 5)
		pressed.border_width_top = 3
		pressed.content_margin_top += 1
		pressed.content_margin_bottom -= 1
		button.add_theme_stylebox_override("normal", pressed)
	elif state == "disabled":
		button.add_theme_stylebox_override("normal", button.get_theme_stylebox("disabled"))
		button.add_theme_color_override("font_color", UiTokens.TEXT_DISABLED)
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16 if height <= UiTokens.H_NORMAL else UiTokens.FONT_20)
	return button


func _badge(text: String, status_key: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TUI.style_badge(label, status_key)
	label.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	label.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	var badge_style := label.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	badge_style.content_margin_left = 10
	badge_style.content_margin_right = 10
	label.add_theme_stylebox_override("normal", badge_style)
	label.custom_minimum_size = Vector2(0, 28)
	return label


func _bar(status_key: String, value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TUI.style_progress_bar(bar, status_key)
	return bar


func _flat(fill: Color, border: Color, border_width: int = 1, radius: int = UiTokens.RADIUS) -> StyleBoxFlat:
	return TUI.new_box(fill, border, border_width, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4), radius)


# ---------------------------------------------------------------- 1 Knöpfe

func _group_buttons(parent: Control) -> void:
	var box := _group(parent, "Knopf in drei Höhen")
	var heights: Array[int] = [UiTokens.H_COMPACT, UiTokens.H_NORMAL, UiTokens.H_PRIMARY]
	var states: Array[String] = ["normal", "hover", "pressed", "disabled"]
	var names: Array[String] = ["Normal", "Überfahren", "Gedrückt", "Gesperrt"]
	for height: int in heights:
		var row := _hbox(box)
		for i in states.size():
			row.add_child(_button(names[i], height, states[i], 140.0))
	var main_row := _hbox(box)
	main_row.add_child(_button("Hauptknopf", UiTokens.H_PRIMARY, "primary", 200.0))


# ---------------------------------------------------------------- 2 Karten

func _group_cards(parent: Control) -> void:
	var box := _group(parent, "Personen-, Trupp- und Schiffskarte")
	box.add_theme_constant_override("separation", UiTokens.SPACE_16)
	var kinds: Array[Dictionary] = [
		{"name": "Mara Voss", "sub": "Truppführerin, bereit"},
		{"name": "Trupp Alpha", "sub": "4 Personen, Feuertrupp"},
		{"name": "Kormoran 7", "sub": "Dropship, Tank 72 %"},
	]
	for kind: Dictionary in kinds:
		var row := _hbox(box, UiTokens.SPACE_8)
		for state in ["normal", "selected", "waiting"]:
			row.add_child(_card(String(kind["name"]), String(kind["sub"]), state))


## Karte ohne Rahmenmalerei. normal: SURFACE_2 / LINE. gewählt: SURFACE_3, Rand AMBER, breiter linker Balken.
## wartend: eine Stufe dunkler (SURFACE_1), gedämpfter Text, Marke in TEXT_MUTED.
func _card_style(state: String) -> StyleBoxFlat:
	var style := _flat(UiTokens.SURFACE_2, UiTokens.LINE, 1, UiTokens.RADIUS)
	if state == "selected":
		style = _flat(UiTokens.SURFACE_3, UiTokens.AMBER, 1, UiTokens.RADIUS)
		style.border_width_left = 5
	elif state == "waiting":
		style = _flat(UiTokens.SURFACE_1, UiTokens.LINE, 1, UiTokens.RADIUS)
	style.content_margin_left = UiTokens.SPACE_12
	style.content_margin_right = UiTokens.SPACE_12
	style.content_margin_top = UiTokens.SPACE_8
	style.content_margin_bottom = UiTokens.SPACE_8
	return style


func _card(card_name: String, sub: String, state: String, use_game_card: bool = false) -> PanelContainer:
	var card: PanelContainer
	if use_game_card:
		var game_card := TacticalCard.new()
		game_card.selected = state == "selected"
		card = game_card
	else:
		card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(state))
	card.custom_minimum_size = Vector2(CARD_W, CARD_H)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var muted: bool = state == "waiting"
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", UiTokens.SPACE_4)
	var title := _label(card_name, UiTokens.FONT_20, UiTokens.TEXT_MUTED if muted else UiTokens.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	top.add_child(title)
	if muted:
		top.add_child(_badge("Wartet", "neutral"))
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", UiTokens.SPACE_4)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(top)
	var sub_label := _label(sub, UiTokens.FONT_16, UiTokens.TEXT_DISABLED if muted else UiTokens.TEXT_MUTED)
	sub_label.clip_text = true
	holder.add_child(sub_label)
	card.add_child(holder)
	return card


# ---------------------------------------------------------------- 3 Lagerfächer

func _group_slots(parent: Control) -> void:
	var box := _group(parent, "Lagerfach")
	var row := _hbox(box, UiTokens.SPACE_24)
	var kinds: Array[String] = ["empty", "filled", "allowed", "forbidden"]
	var names: Array[String] = ["Leer", "Gefüllt", "Erlaubtes Ziel", "Verbotenes Ziel"]
	for i in kinds.size():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", UiTokens.SPACE_4)
		cell.add_child(_slot(kinds[i]))
		cell.add_child(_label(names[i], UiTokens.FONT_16, UiTokens.TEXT_MUTED))
		row.add_child(cell)


func _slot(kind: String) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(SLOT_W, SLOT_H)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: Color = UiTokens.SURFACE_2 if kind == "filled" else UiTokens.SURFACE_1
	var border: Color = UiTokens.LINE
	var width: int = 1
	if kind == "allowed":
		fill = Color(UiTokens.GREEN, 0.14)
		border = UiTokens.GREEN
		width = 2
	elif kind == "forbidden":
		fill = Color(UiTokens.RED, 0.14)
		border = UiTokens.RED
		width = 2
	slot.add_theme_stylebox_override("panel", _flat(fill, border, width))
	if kind == "empty":
		slot.add_child(HATCH.new())
	elif kind == "filled":
		var holder := VBoxContainer.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.add_child(_label("Karabiner", UiTokens.FONT_16, UiTokens.TEXT, true))
		holder.add_child(_label("x 2", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
		slot.add_child(holder)
	return slot


# ---------------------------------------------------------------- 4 Listenbausteine

func _group_list_parts(parent: Control) -> void:
	var box := _group(parent, "Liste, Balken, Marke, Tastenkappe, Hinweis, Meldung")
	# Liste mit Reitern
	var tabs := TabBar.new()
	for tab_title in ["Waffen", "Ausrüstung", "Material"]:
		tabs.add_tab(tab_title)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tabs.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	tabs.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	tabs.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	box.add_child(tabs)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", UiTokens.SPACE_4)
	box.add_child(list)
	var rows: Array[Array] = [["Karabiner K-12", "x 2", false], ["Pistole P-9", "x 1", true], ["Granatwerfer", "x 1", false], ["Signalpistole", "x 3", false]]
	for entry: Array in rows:
		var line := PanelContainer.new()
		line.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var selected: bool = bool(entry[2])
		line.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_3 if selected else UiTokens.SURFACE_1, UiTokens.AMBER if selected else UiTokens.LINE, 1, UiTokens.RADIUS_CHIP))
		var inner := HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_label := _label(String(entry[0]), UiTokens.FONT_16, UiTokens.TEXT)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.add_child(name_label)
		inner.add_child(_label(String(entry[1]), UiTokens.FONT_16, UiTokens.TEXT_MUTED))
		line.add_child(inner)
		list.add_child(line)
	# Balken
	var bars := _hbox(box, UiTokens.SPACE_24)
	var bar_data: Array[Array] = [["Fortschritt", "neutral", 0.45], ["Bereit", "success", 0.85], ["Knapp", "danger", 0.2]]
	for entry: Array in bar_data:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", UiTokens.SPACE_4)
		cell.add_child(_label(String(entry[0]), UiTokens.FONT_16, UiTokens.TEXT_MUTED))
		cell.add_child(_bar(String(entry[1]), float(entry[2])))
		bars.add_child(cell)
	# Marken
	var badges := _hbox(box)
	for entry: Array in [["Bereit", "success"], ["Warnung", "warning"], ["Gefahr", "danger"], ["Funk", "accent"], ["Neutral", "neutral"]]:
		badges.add_child(_badge(String(entry[0]), String(entry[1])))
	# Tastenkappen
	var keys := _hbox(box, UiTokens.SPACE_16)
	for entry: Array in [["E", "Benutzen"], ["Leertaste", "Pause"], ["Esc", "Menü"]]:
		var pair := _hbox(keys, UiTokens.SPACE_8)
		pair.add_child(_keycap(String(entry[0])))
		pair.add_child(_label(String(entry[1]), UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	# Hinweis
	var hint := PanelContainer.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.custom_minimum_size = Vector2(420, 0)
	hint.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hint.add_theme_stylebox_override("panel", _flat(UiTokens.INK, UiTokens.LINE, 1, UiTokens.RADIUS_CHIP))
	var hint_box := VBoxContainer.new()
	hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_box.add_child(_label("Sanitäter", UiTokens.FONT_16, UiTokens.TEXT, true))
	hint_box.add_child(_label("Heilt Verwundete im Umkreis von 6 Feldern.", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	hint.add_child(hint_box)
	box.add_child(hint)
	# Meldungsstreifen
	for entry: Array in [["Info", "Funkspruch von der Basis eingegangen.", UiTokens.TEAL], ["Warnung", "Treibstoff unter 30 Prozent.", UiTokens.AMBER], ["Gefahr", "Kormoran 7 unter Beschuss.", UiTokens.RED]]:
		box.add_child(_strip(String(entry[0]), String(entry[1]), entry[2] as Color))


func _keycap(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.custom_minimum_size = Vector2(32, 32)
	var style := _flat(UiTokens.SURFACE_3, UiTokens.LINE, 1, UiTokens.RADIUS_CHIP)
	style.border_width_bottom = 3
	cap.add_theme_stylebox_override("panel", style)
	var label := _label(text, UiTokens.FONT_16, UiTokens.TEXT, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(label)
	return cap


func _strip(tag: String, message: String, color: Color) -> HBoxContainer:
	var strip := HBoxContainer.new()
	strip.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	strip.add_theme_constant_override("separation", 0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := ColorRect.new()
	bar.color = color
	bar.custom_minimum_size = Vector2(4, 0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(bar)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, 0))
	var inner := _hbox(panel, UiTokens.SPACE_12)
	inner.add_child(_label(tag.to_upper(), UiTokens.FONT_16, color, true))
	inner.add_child(_label(message, UiTokens.FONT_16, UiTokens.TEXT))
	strip.add_child(panel)
	return strip


# ---------------------------------------------------------------- 6 Auswahl, zwei Fassungen

func _group_selection(parent: Control) -> void:
	var box := _group(parent, "Auswahl, zwei Fassungen")
	box.add_theme_constant_override("separation", UiTokens.SPACE_24)
	box.add_child(_selection_version("Fassung A: gelber Vollrahmen (heute)", false))
	box.add_child(_selection_version("Fassung B: Eckwinkel in Amber", true))


## Eine Fassung: Karte, Lagerfach und Listenzeile nebeneinander, jeweils gewählt.
func _selection_version(title: String, corners: bool) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", UiTokens.SPACE_12)
	cell.add_child(_label(title, UiTokens.FONT_16, UiTokens.TEXT_MUTED, true))
	var row := _hbox(cell, UiTokens.SPACE_16)
	var card := _card("Mara Voss", "Truppführerin", "selected" if not corners else "normal", not corners)
	var slot := _slot("filled")
	var line := PanelContainer.new()
	line.custom_minimum_size = Vector2(130, UiTokens.H_PRIMARY)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner := HBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := _label("Pistole P-9", UiTokens.FONT_16, UiTokens.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(name_label)
	inner.add_child(_label("x 1", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	line.add_child(inner)
	for item: Control in [card, slot, line]:
		row.add_child(item)
	card.custom_minimum_size = Vector2(CARD_W - 16, SEL_H)
	if corners:
		# Gewählt ohne Vollrahmen: gleiche Füllung wie in Fassung A, Rand wie ungewählt, dazu die Winkel.
		card.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_3, UiTokens.LINE, 1, UiTokens.RADIUS))
		slot.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_3, UiTokens.LINE, 1))
		line.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_3, UiTokens.LINE, 1, UiTokens.RADIUS_CHIP))
		for item: Control in [card, slot, line]:
			item.ready.connect(func() -> void: CORNERS.new().attach(item))
	else:
		slot.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_3, UiTokens.AMBER, 2))
		line.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_3, UiTokens.AMBER, 2, UiTokens.RADIUS_CHIP))
	return cell


# ---------------------------------------------------------------- 5 Flächenarten

func _group_surfaces(parent: Control) -> void:
	var box := _group(parent, "Drei Flächenarten")
	box.add_theme_constant_override("separation", UiTokens.SPACE_16)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_surface_sicht())
	box.add_child(_surface_smart())
	box.add_child(_surface_terminal())


func _surface_sicht() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", TUI.build_flat_stylebox(UiTokens.SURFACE_1, UiTokens.LINE, TUI.CORNER_RADIUS, 1, Vector4(PAD, PAD, PAD, PAD), 1.0, 0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	panel.add_child(column)
	var tag := _label("Sicht", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	column.add_child(tag)
	var heading := Label.new()
	heading.text = "Trupp Alpha"
	TUI.style_section_heading(heading, UiTokens.FONT_20)
	column.add_child(heading)
	var text := Label.new()
	text.text = "Taktische Fläche im Einsatz: Karten, Lage, Befehle."
	TUI.style_label(text, true, UiTokens.FONT_16)
	column.add_child(text)
	var row := _hbox(column)
	row.add_child(_button("Befehl", UiTokens.H_NORMAL, "normal", 130.0))
	row.add_child(_button("Halten", UiTokens.H_NORMAL, "normal", 130.0))
	column.add_child(_surface_row(TUI.build_flat_stylebox(UiTokens.SURFACE_2, UiTokens.LINE, TUI.CORNER_RADIUS, 1, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4)), "Karabiner K-12", "x 2"))
	column.add_child(_bar("success", 0.7))
	return panel


func _surface_smart() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.theme = SMT.get_theme()
	var smart_style := SMT.box("panel").duplicate() as StyleBoxFlat
	smart_style.set_content_margin_all(PAD)
	panel.add_theme_stylebox_override("panel", smart_style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	panel.add_child(column)
	column.add_child(_label("Smart Mobile", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true))
	var heading := _label("Aufträge", UiTokens.FONT_20, UiTokens.TEXT, true)
	column.add_child(heading)
	var text := _label("Handgerät in der Basis: Aufträge, Ziele, Nachrichten.", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	column.add_child(text)
	var row := _hbox(column)
	for caption in ["Ansehen", "Annehmen"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(130, UiTokens.H_NORMAL)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
		button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		row.add_child(button)
	var smart_row_style := SMT.box("shell").duplicate() as StyleBoxFlat
	smart_row_style.set_content_margin_all(UiTokens.SPACE_8)
	column.add_child(_surface_row(smart_row_style, "Satelliten bergen", "2 Tage"))
	column.add_child(_bar("neutral", 0.4))
	return panel


func _surface_terminal() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", BMS.box(BMS.INK, PAD))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	panel.add_child(column)
	column.add_child(_label("Terminal", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true))
	var heading := _label("Lager Basis", UiTokens.FONT_20, UiTokens.TEXT, true)
	column.add_child(heading)
	var text := Label.new()
	text.text = "Verwaltung der Basis: Lager, Personal, Werkstatt."
	BMS.label(text, UiTokens.FONT_16, true)
	column.add_child(text)
	var row := _hbox(column)
	for caption in ["Ansehen", "Sortieren"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(130, UiTokens.H_NORMAL)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_NONE
		BMS.button(button, false)
		button.custom_minimum_size = Vector2(130, UiTokens.H_NORMAL)
		button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
		row.add_child(button)
	column.add_child(_surface_row(BMS.box(BMS.CARD, UiTokens.SPACE_8), "Karabiner K-12", "x 2"))
	var readout := PanelContainer.new()
	readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	readout.add_theme_stylebox_override("panel", _flat(UiTokens.TERMINAL_BG, UiTokens.LINE, 1, UiTokens.RADIUS_CHIP))
	readout.add_child(_label("LAGER 128 von 200 Plätzen belegt", UiTokens.FONT_16, UiTokens.TERMINAL_TEXT))
	column.add_child(readout)
	return panel


func _surface_row(style: StyleBoxFlat, name_text: String, value_text: String) -> PanelContainer:
	var line := PanelContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	line.add_theme_stylebox_override("panel", style)
	var inner := HBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := _label(name_text, UiTokens.FONT_16, UiTokens.TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(name_label)
	inner.add_child(_label(value_text, UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	line.add_child(inner)
	return line


# ---------------------------------------------------------------- Bewegungstafel (O3)

## Eine Zeile je Bewegung: [Kennung, Titel, Beschreibung, Gesamtdauer in s, Zeitpunkt "Mitte" in s].
const MOTION_ROWS: Array = [
	["appear", "appear", "Einblenden, 12 px von unten, 0,15 s", UiTokens.T_150, UiTokens.T_150 * 0.5],
	["disappear", "disappear", "Ausblenden, 12 px nach unten, dann unsichtbar, 0,10 s", UiTokens.T_100, UiTokens.T_100 * 0.5],
	["press", "press", "Knopf 1 px nach unten und zurück, 0,10 s", UiTokens.T_100, UiTokens.T_100 * 0.5],
	["count_to", "count_to", "Zahl zählt hoch (0 bis 1250), 0,30 s", UiTokens.T_300, UiTokens.T_300 * 0.5],
	["fill_to", "fill_to", "Balken füllt sich (0 bis 80 %), 0,20 s", UiTokens.T_200, UiTokens.T_200 * 0.5],
	["lift", "lift", "Beim Ziehen: Größe 1,04, 0,10 s", UiTokens.T_100, UiTokens.T_100 * 0.5],
	["settle", "settle", "Einrasten: zurück auf 1, mit Nachfedern, 0,15 s", UiTokens.T_150, UiTokens.T_150 * 0.5],
	["fly_back", "fly_back", "Zurück zur Ausgangslage, 0,20 s", UiTokens.T_200, UiTokens.T_200 * 0.5],
	["pulse", "pulse_start / stop", "Ruhiges Pulsieren der Deckkraft, ein Zyklus 1,8 s", UiMotion.PULSE_HALF * 2.0, UiMotion.PULSE_HALF],
	["flash", "flash", "Kurz zur Farbe (Amber) und zurück, 0,30 s", UiTokens.T_100 + UiTokens.T_200, UiTokens.T_100],
]
const MOTION_LABEL_W: int = 380
const MOTION_COL_X: Array[int] = [420, 900, 1380]
const MOTION_COL_W: int = 460
const MOTION_ROW_Y: int = 124
const MOTION_ROW_H: int = 90
const MOTION_SAMPLE_POS: Vector2 = Vector2(24.0, 22.0)


func _build_motion_board() -> void:
	var background := ColorRect.new()
	background.color = UiTokens.INK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var title := _label("BEWEGUNG: ANFANG, MITTE, ENDE", UiTokens.FONT_26, UiTokens.TEXT, true)
	title.position = Vector2(MARGIN, MARGIN)
	add_child(title)
	var headings: Array[String] = ["Anfang", "Mitte", "Ende"]
	for col in 3:
		var heading := _label(headings[col].to_upper(), UiTokens.FONT_20, UiTokens.TEXT_MUTED, true)
		heading.position = Vector2(MOTION_COL_X[col] + MOTION_SAMPLE_POS.x, 80)
		add_child(heading)
	var rule := ColorRect.new()
	rule.color = UiTokens.LINE
	rule.position = Vector2(MARGIN, 114)
	rule.size = Vector2(1920 - 2 * MARGIN, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	for row_index in MOTION_ROWS.size():
		var spec: Array = MOTION_ROWS[row_index]
		var row_y: int = MOTION_ROW_Y + row_index * MOTION_ROW_H
		var name_label := _label(String(spec[1]), UiTokens.FONT_20, UiTokens.TEXT, true)
		name_label.position = Vector2(MARGIN, row_y + 14)
		add_child(name_label)
		var note := _label(String(spec[2]), UiTokens.FONT_14, UiTokens.TEXT_MUTED)
		note.position = Vector2(MARGIN, row_y + 44)
		note.size = Vector2(MOTION_LABEL_W - 16, 40)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(note)
		var line := ColorRect.new()
		line.color = Color(UiTokens.LINE, 0.5)
		line.position = Vector2(MARGIN, row_y + MOTION_ROW_H - 1)
		line.size = Vector2(1920 - 2 * MARGIN, 1)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(line)
		var total: float = float(spec[3])
		var times: Array[float] = [0.0, float(spec[4]), total + 0.05]
		for col in 3:
			_motion_cell(String(spec[0]), Vector2(MOTION_COL_X[col], row_y), times[col])


## Eine Zelle: Baustein, Bewegung starten, den Tween anhalten und auf den Zeitpunkt vorspulen.
func _motion_cell(kind: String, cell_pos: Vector2, at_time: float) -> void:
	var holder := Control.new()
	holder.position = cell_pos
	holder.size = Vector2(MOTION_COL_W, MOTION_ROW_H)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var sample: Control
	match kind:
		"press":
			var button := _button("Knopf", UiTokens.H_NORMAL, "normal", 160.0)
			button.size = button.custom_minimum_size
			sample = button
		"count_to":
			sample = _label("0 Cr", UiTokens.FONT_26, UiTokens.TEXT, true)
			sample.size = Vector2(200, 36)
		"fill_to":
			sample = _bar("success", 0.0)
			sample.size = Vector2(320, 10)
			sample.position = MOTION_SAMPLE_POS + Vector2(0, 14)
		"pulse":
			sample = _badge("Funk", "accent")
			sample.size = sample.get_combined_minimum_size()
		_:
			sample = _motion_panel("Karabiner K-12  x 2")
	if kind != "fill_to":
		sample.position = MOTION_SAMPLE_POS
	holder.add_child(sample)
	var target_global: Vector2 = holder.global_position + MOTION_SAMPLE_POS
	match kind:
		"appear":
			UiMotion.appear(sample, Vector2(0, 12))
		"disappear":
			UiMotion.disappear(sample, Vector2(0, 12))
		"press":
			UiMotion.press(sample)
		"count_to":
			UiMotion.count_to(sample as Label, 0.0, 1250.0, "%d Cr")
		"fill_to":
			UiMotion.fill_to(sample as Range, 0.8)
		"lift":
			UiMotion.lift(sample)
		"settle":
			UiMotion.lift(sample)
			_motion_jump(sample, 1.0)
			UiMotion.settle(sample)
		"fly_back":
			UiMotion.lift(sample)
			_motion_jump(sample, 1.0)
			sample.position = MOTION_SAMPLE_POS + Vector2(210, 0)
			UiMotion.fly_back(sample, target_global)
		"pulse":
			UiMotion.pulse_start(sample)
		"flash":
			UiMotion.flash(sample, UiTokens.AMBER)
	if kind == "disappear" and at_time > UiTokens.T_100:
		var hint := _label("unsichtbar", UiTokens.FONT_16, UiTokens.TEXT_DISABLED)
		hint.position = MOTION_SAMPLE_POS + Vector2(0, 8)
		holder.add_child(hint)
	_motion_jump(sample, at_time)


## Hält den laufenden Tween des Bausteins an und spult ihn um seconds vor (0 = Anfang bleibt stehen).
func _motion_jump(control: Control, seconds: float) -> void:
	var tween: Tween = UiMotion.tween_of(control)
	if tween == null or not tween.is_valid():
		return
	tween.pause()
	if seconds > 0.0:
		tween.custom_step(seconds)


func _motion_panel(text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(240, UiTokens.H_PRIMARY)
	panel.size = panel.custom_minimum_size
	panel.add_theme_stylebox_override("panel", _flat(UiTokens.SURFACE_2, UiTokens.LINE, 1, UiTokens.RADIUS))
	panel.add_child(_label(text, UiTokens.FONT_16, UiTokens.TEXT))
	return panel


# ---------------------------------------------------------------- Rahmen-Tafel (O5a)

## Ein Bildschirm nach Entwurf E1 (O5a-2): Karte (Platzhalter) randlos über das ganze Bild, darüber Kopfzeile, Leiste, schwebendes
## Smart Mobile, Leute-Karten, rechte Spalte und Band. Zwei Zustände: shell_apply_state("e1a") und ("e1b").
func _build_shell_board() -> void:
	var map := ColorRect.new()
	map.name = "Karte"
	map.color = UiTokens.MAP_PLANET_ROCK
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(map)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_shell_header = SHELL_HEADER.new()
	_shell_header.call("set_location_path", PackedStringArray(["Börner", "Asterholm", "Heimatbasis"]))
	_shell_header.call("set_stats", {"credits": 500, "people_base": 2, "people_away": 0, "ships_base": 1, "ships_away": 0, "fuel": 60, "fuel_max": 100})
	_shell_header.call("set_saved_time", "Gespeichert 23:02")
	column.add_child(_shell_header)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_shell_rail = SHELL_RAIL.new()
	# id, Name, Abzeichen, Elternpunkt, neue Gruppe
	var entries: Array[Array] = [
		["jobs", "Smart Mobile", "1", "", false], ["base", "Basis", "", "", true], ["build", "Bauen", "", "base", false],
		["workshop", "Werkstatt", "", "base", false], ["inventory", "Lager", "", "base", false], ["data", "Datenterminal", "", "base", false],
		["personnel", "Personal", "", "", true], ["squad", "Trupp", "", "", false], ["mission", "Flugdeck", "", "", true],
		["service", "RRR-Service", "", "mission", false], ["map", "Sternkarte", "", "", true]]
	for entry: Array in entries:
		_shell_rail.call("add_entry", String(entry[0]), SHELL_ICONS.get_icon(String(entry[0])), String(entry[1]), String(entry[2]), String(entry[3]), bool(entry[4]))
	body.add_child(_shell_rail)
	_shell_stage = Control.new()
	_shell_stage.name = "Flaeche"
	_shell_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shell_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_shell_stage)
	_shell_side = SHELL_SIDE.new()
	_shell_stage.add_child(_shell_side)
	_shell_people = SHELL_PEOPLE.new()
	_shell_people.call("set_people", [{"id": "av", "name": "Anja Voss", "status": "Truppführerin · wach"}, {"id": "ti", "name": "Tomas Ibarra", "status": "Pilot · im Lager"}])
	_shell_people.anchor_top = 1.0
	_shell_people.anchor_bottom = 1.0
	_shell_people.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_shell_people.offset_left = UiTokens.SPACE_16
	_shell_stage.add_child(_shell_people)
	_shell_drawer = SHELL_DRAWER.new()
	_shell_stage.add_child(_shell_drawer)
	_shell_band = SHELL_BAND.new()
	_shell_band.anchor_top = 1.0
	_shell_band.anchor_bottom = 1.0
	_shell_band.anchor_right = 1.0
	_shell_band.offset_top = -SHELL_BAND_H
	_shell_band.offset_bottom = 0.0
	_shell_band.offset_left = 0.0
	_shell_band.offset_right = 0.0
	_shell_stage.add_child(_shell_band)
	_shell_band.call("set_commands", [
		{"id": "bewegen", "label": "Bewegen", "icon": "bewegen"}, {"id": "einsteigen", "label": "Einsteigen", "icon": "einsteigen"},
		{"id": "aussteigen", "label": "Aussteigen", "icon": "aussteigen", "enabled": false}, {"id": "ausruesten", "label": "Ausrüsten", "icon": "ausruesten"},
		{"id": "pilot", "label": "Pilot", "icon": "pilot"}, {"id": "schlafen", "label": "Schlafen", "icon": "schlafen"},
		{"id": "aufwecken", "label": "Aufwecken", "icon": "aufwecken", "enabled": false}, {"id": "details", "label": "Details", "icon": "details"},
		{"id": "abbrechen", "label": "Abbrechen", "icon": "abbrechen"}])
	_shell_place_people(0)
	shell_apply_state("e1a")


## Zustand E1a: Leiste zu, nichts gewählt, Auftragskarte aufgeklappt, Funk mit zwei Zeilen.
## Zustand E1b: Leiste auf, Smart Mobile als schwebendes Gerät, Person gewählt, Band mit Kacheln und Detailkarte.
func shell_apply_state(state: String) -> void:
	if _shell_rail == null or _shell_drawer == null:
		return
	var detail: bool = state == "e1b"
	_shell_state = state
	_shell_rail.call("set_collapsed", not detail)
	_shell_rail.call("set_active", "jobs" if detail else "base")
	_shell_people.call("set_selected", "av" if detail else "")
	var inset: int = SHELL_BAND_H if detail else 0
	_shell_drawer.call("set_bottom_inset", inset)
	_shell_side.call("set_bottom_inset", inset)
	_shell_place_people(inset)
	if detail:
		_shell_side.call("set_step", "Kampagne · Schritt 1 von 7", "Mondbasis vorbereiten", [{"text": "Als Nächstes: Satellitenauftrag annehmen", "done": false, "plain": true}])
		_shell_side.call("set_ships", [{"id": "e1", "name": "Entermesser 1", "state": "am Boden", "seats_compact": "0 von 8"}], true)
		_shell_side.call("set_radio_lines", [{"time": "23:13", "text": "Anja: Bereit. Sag an."}])
		if _shell_device == null or not is_instance_valid(_shell_device):
			_shell_device = _shell_device_content()
		_shell_device_compact()
		if not bool(_shell_drawer.call("is_open")):
			_shell_drawer.call("open_floating", "jobs", _shell_device, SHELL_DEVICE_W, "Smart Mobile · SM-01")
		_shell_band.call("show_selection", "Anja Voss", _shell_band_detail())
	else:
		_shell_side.call("set_step", "Kampagne · Schritt 1 von 7", "Mondbasis vorbereiten", [
			{"text": "Zwei Personen ausrüsten", "done": true}, {"text": "Satellitenauftrag im Smart Mobile annehmen", "done": false},
			{"text": "Pilot und Trupp an Bord, abheben", "done": false}])
		_shell_side.call("set_ships", [{"id": "e1", "name": "Entermesser 1", "state": "am Boden", "fuel": 60, "fuel_max": 100, "seats_text": "0 von 8 belegt, kein Pilot"}])
		_shell_side.call("set_radio_lines", [{"time": "23:01", "text": "Tomas: Bin im Lager. Fasst bitte nichts an."}, {"time": "23:02", "text": "Basis: Stand gespeichert."}])
		if bool(_shell_drawer.call("is_open")):
			_shell_drawer.call("close")
		_shell_band.call("clear_selection")


## Leute-Karten: links Leistenbreite + 16 (die Fläche beginnt schon an der Leiste, also 16), unten 16 plus Bandhöhe.
func _shell_place_people(inset: int) -> void:
	_shell_people.offset_bottom = -float(UiTokens.SPACE_16 + inset)
	_shell_people.offset_top = _shell_people.offset_bottom


## Beim niedrigen Bild (720) zeigt das Gerät nur die Kampagne, damit es nicht über die Leute-Karten und das Band ragt.
func _shell_device_compact() -> void:
	var low: bool = get_viewport_rect().size.y < 900.0
	for extra: Node in _shell_device_extras:
		if is_instance_valid(extra):
			(extra as Control).visible = not low


func shell_stage() -> Control:
	return _shell_stage


func _exit_tree() -> void:
	if _shell_device != null and is_instance_valid(_shell_device) and _shell_device.get_parent() == null:
		_shell_device.free()


func _shell_eyebrow(text: String) -> Label:
	return _label(text.to_upper(), UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)


## Beispielinhalt des Smart Mobile nach E1b (Reiter, Kampagnenauftrag, Läuft gerade, Daueraufträge).
func _shell_device_content() -> Control:
	_shell_device_extras.clear()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_4 + 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UiTokens.SPACE_4)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tab_names: Array[String] = ["Aufträge", "Börse", "Routen", "Nachrichten", "Hilfe"]
	for i in tab_names.size():
		tabs.add_child(_shell_tab(tab_names[i], i == 0))
	column.add_child(tabs)
	column.add_child(_shell_eyebrow("Kampagne"))
	column.add_child(_shell_mission_card())
	var extras: Array[Control] = []
	extras.append(_shell_eyebrow("Läuft gerade"))
	var running := PanelContainer.new()
	running.mouse_filter = Control.MOUSE_FILTER_IGNORE
	running.add_theme_stylebox_override("panel", TUI.new_box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_4 + 2, UiTokens.SPACE_12, UiTokens.SPACE_4 + 2)))
	var running_row := HBoxContainer.new()
	running_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var running_text := VBoxContainer.new()
	running_text.add_theme_constant_override("separation", 0)
	running_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	running_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	running_text.add_child(_label("Rebellen hetzen · 50 Cr je Gegner", UiTokens.FONT_16, UiTokens.TEXT))
	running_text.add_child(_label("3 erledigt, 150 Cr verdient", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	running_row.add_child(running_text)
	running_row.add_child(_button("Abgeben", UiTokens.H_COMPACT, "normal", 96.0))
	running.add_child(running_row)
	extras.append(running)
	extras.append(_shell_eyebrow("Daueraufträge"))
	extras.append(_shell_standing("Fracht: 4 Kisten C-Benit nach Aschental", "Annahme beim Händler in Kestrel", "30 Cr", false))
	extras.append(_shell_standing("Mining: A-Benit in Aschental", "Gesperrt. Braucht ein Hand-Mining-Tool.", "8 Cr je Stück", true))
	for extra: Control in extras:
		column.add_child(extra)
		_shell_device_extras.append(extra)
	return column


func _shell_tab(text: String, active: bool) -> Button:
	var tab := Button.new()
	tab.text = text
	tab.focus_mode = Control.FOCUS_NONE
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	var line: StyleBoxFlat = TUI.new_box(Color(UiTokens.SURFACE_1, 0.0), UiTokens.AMBER if active else Color(UiTokens.AMBER, 0.0), 0, Vector4(UiTokens.SPACE_12, 0, UiTokens.SPACE_12, 0), 0)
	line.border_width_bottom = 2
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		tab.add_theme_stylebox_override(style_name, line)
	tab.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	tab.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		tab.add_theme_color_override(color_name, UiTokens.TEXT if active else UiTokens.TEXT_MUTED)
	return tab


func _shell_mission_card() -> Control:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", TUI.new_box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_12, UiTokens.SPACE_16, UiTokens.SPACE_12)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_4 + 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _label("Satellitendaten bergen", UiTokens.FONT_20, UiTokens.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_label("150 Cr", UiTokens.FONT_20, UiTokens.TEXT, true))
	column.add_child(head)
	var text := _label("Absturzstelle finden, Daten sichern, zur Heimatbasis bringen und hochladen.", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	var facts := GridContainer.new()
	facts.columns = 3
	facts.add_theme_constant_override("h_separation", UiTokens.SPACE_8)
	facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for fact: Array in [["Ort", "Neralis · Aschental"], ["Gefahr", "gering"], ["Sprit hin und zurück", "22 von 60"]]:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var caption := _label(String(fact[0]), UiTokens.FONT_16, UiTokens.TEXT_MUTED)
		caption.clip_text = true
		cell.add_child(caption)
		var value := _label(String(fact[1]), UiTokens.FONT_16, UiTokens.TEXT)
		value.clip_text = true
		cell.add_child(value)
		facts.add_child(cell)
	column.add_child(facts)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiTokens.SPACE_8)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var accept := _button("Auftrag annehmen", UiTokens.H_PRIMARY, "primary", 168.0)
	accept.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	buttons.add_child(accept)
	var show_on_map := _button("Auf Karte zeigen", UiTokens.H_PRIMARY, "normal", 144.0)
	show_on_map.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	buttons.add_child(show_on_map)
	column.add_child(buttons)
	card.ready.connect(func() -> void: CORNERS.new().configure(10, 2, 3).attach(card))
	return card


func _shell_standing(title: String, sub: String, reward: String, locked: bool) -> Control:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", TUI.new_box(UiTokens.SURFACE_1 if locked else UiTokens.SURFACE_2, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_4 + 2, UiTokens.SPACE_16, UiTokens.SPACE_4 + 2)))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text_color: Color = UiTokens.TEXT_DISABLED if locked else UiTokens.TEXT
	var sub_color: Color = UiTokens.TEXT_DISABLED if locked else UiTokens.TEXT_MUTED
	var title_label := _label(title, UiTokens.FONT_16, text_color)
	title_label.clip_text = true
	texts.add_child(title_label)
	var sub_label := _label(sub, UiTokens.FONT_16, sub_color)
	sub_label.clip_text = true
	texts.add_child(sub_label)
	row.add_child(texts)
	row.add_child(_label(reward, UiTokens.FONT_16, text_color, true))
	card.add_child(row)
	return card


## Detailkarte des Bands nach E1b: Porträt 96 x 96 (Platzhalter), Name mit Stift, Zeilen, Hinweis rechts.
func _shell_band_detail() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := PanelContainer.new()
	portrait.custom_minimum_size = Vector2(96, 96)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.add_theme_stylebox_override("panel", TUI.new_box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0))
	var initials := _label("AV", UiTokens.FONT_26, UiTokens.TEXT_MUTED, true)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(initials)
	row.add_child(portrait)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", UiTokens.SPACE_4)
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(_label("Anja Voss", UiTokens.FONT_20, UiTokens.TEXT, true))
	var pencil: Button = SHELL_STYLE.icon_button("stift", Vector2(UiTokens.H_COMPACT - 4, UiTokens.H_COMPACT - 4), 16, UiTokens.TEXT_MUTED)
	pencil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(pencil)
	texts.add_child(name_row)
	texts.add_child(_label("Truppführerin · in der Basis · wach", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	texts.add_child(_label("Anzug · Pistole · 1 Magazin", UiTokens.FONT_16, UiTokens.TEXT))
	var rest_row := HBoxContainer.new()
	rest_row.add_theme_constant_override("separation", UiTokens.SPACE_8 - 2)
	rest_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tick := PanelContainer.new()
	tick.custom_minimum_size = Vector2(16, 16)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.add_theme_stylebox_override("panel", TUI.new_box(UiTokens.AMBER, UiTokens.AMBER, 0, Vector4(2, 2, 2, 2), UiTokens.RADIUS_CHIP))
	tick.add_child(SHELL_ICONS.icon_rect("haken", 12, UiTokens.INK))
	rest_row.add_child(tick)
	rest_row.add_child(_label("Automatisch ruhen", UiTokens.FONT_16, UiTokens.TEXT_MUTED))
	texts.add_child(rest_row)
	row.add_child(texts)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var hint := _label("Doppelklick auf das Porträt: Charakterblatt", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	return row

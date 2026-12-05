class_name UiShellSide
extends Control
## Rechte Spalte (Paket O5a-2, Entwurf E1): drei Teile, jeder einzeln ein- und ausblendbar.
##   Auftragskarte (Kampagnenschritt), Schiffskarten, Funk.
## Die Überlagerung füllt die Fläche unter der Kopfzeile (Vollbild-Anker); Wurzel und alles außerhalb der Tafeln ist klickdurchlässig.
## Oben rechts liegen Auftragskarte und Schiffskarten (Breite 320, Abstand 8, rechts 16, oben 16 vom Fläche-Rand = 48 vom Bildrand),
## unten rechts der Funk (Breite 320, rechts 16, unten 16; mit Band unten 136, siehe set_bottom_inset).
##
## set_step(overline, title, steps)   Auftragskarte: Überzeile, Titel, Schritte {text, done}. Einklappbar (Pfeil oben rechts): zeigt dann nur Überzeile und Titel.
## set_ships(entries)                 Schiffskarten {id, name, state, fuel, fuel_max, seats_text}; Signal ship_pressed(id). Spritbalken in TEAL.
## set_radio_lines(lines)             Funk {time, text}, Reihenfolge alt nach neu; zeigt die letzten drei, die neueste oben.
## set_part_visible(part, visible)    part = PART_STEP, PART_SHIPS oder PART_RADIO.
## set_bottom_inset(px)               Abstand des Funks vom unteren Rand zusätzlich zu 16 (Bandhöhe, wenn das Band sichtbar ist).

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")

signal ship_pressed(id: String)
signal step_collapsed_changed(collapsed: bool)

const PART_STEP: String = "step"
const PART_SHIPS: String = "ships"
const PART_RADIO: String = "radio"
const WIDTH: int = 320
const MARGIN: int = UiTokens.SPACE_16
const GAP: int = UiTokens.SPACE_8
const RADIO_LINES: int = 3
const FLAG_SIZE: int = 12
const FLAG_DONE_SIZE: int = 14

var _top: VBoxContainer
var _step_card: PanelContainer
var _step_overline: Label
var _step_title: Label
var _step_list: VBoxContainer
var _step_toggle: Button
var _step_collapsed: bool = false
var _ships_box: VBoxContainer
var _ship_cards: Dictionary = {}
var _radio_card: PanelContainer
var _radio_list: VBoxContainer
var _radio_texts: Array[String] = []
var _bottom_inset: int = 0
var _parts: Dictionary = {PART_STEP: true, PART_SHIPS: true, PART_RADIO: true}


func _init() -> void:
	name = "UiShellSide"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top()
	_build_radio()


func _build_top() -> void:
	_top = VBoxContainer.new()
	_top.name = "Oben"
	_top.add_theme_constant_override("separation", GAP)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.anchor_left = 1.0
	_top.anchor_right = 1.0
	_top.offset_left = -(MARGIN + WIDTH)
	_top.offset_right = -MARGIN
	_top.offset_top = MARGIN
	_top.offset_bottom = MARGIN
	add_child(_top)
	_step_card = PanelContainer.new()
	_step_card.name = "Auftragskarte"
	_step_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_step_card.custom_minimum_size = Vector2(WIDTH, 0)
	_step_card.add_theme_stylebox_override("panel", STYLE.tile_box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_12, UiTokens.SPACE_16, UiTokens.SPACE_12)))
	_top.add_child(_step_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_card.add_child(column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	_step_overline = STYLE.label("", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	_step_overline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_overline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_step_overline.clip_text = true
	head.add_child(_step_overline)
	_step_toggle = STYLE.icon_button("pfeil_unten", Vector2(UiTokens.H_COMPACT - 4, UiTokens.H_COMPACT - 4), 16, UiTokens.TEXT_MUTED, UiTokens.SURFACE_1, UiTokens.SURFACE_1)
	_step_toggle.name = "Einklappen"
	_step_toggle.flat = true
	_step_toggle.tooltip_text = "Auftrag einklappen"
	_step_toggle.pressed.connect(func() -> void: set_step_collapsed(not _step_collapsed))
	head.add_child(_step_toggle)
	_step_title = STYLE.label("", UiTokens.FONT_20, UiTokens.TEXT, true)
	_step_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_step_title)
	_step_list = VBoxContainer.new()
	_step_list.name = "Schritte"
	_step_list.add_theme_constant_override("separation", UiTokens.SPACE_8 - 2)
	_step_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_step_list)
	_ships_box = VBoxContainer.new()
	_ships_box.name = "Schiffe"
	_ships_box.add_theme_constant_override("separation", GAP)
	_ships_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(_ships_box)


func _build_radio() -> void:
	_radio_card = PanelContainer.new()
	_radio_card.name = "Funk"
	_radio_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_card.visible = false
	_radio_card.anchor_left = 1.0
	_radio_card.anchor_right = 1.0
	_radio_card.anchor_top = 1.0
	_radio_card.anchor_bottom = 1.0
	_radio_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_radio_card.add_theme_stylebox_override("panel", STYLE.tile_box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0, Vector4(UiTokens.SPACE_16, 10, UiTokens.SPACE_16, UiTokens.SPACE_12)))
	add_child(_radio_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8 - 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_card.add_child(column)
	column.add_child(STYLE.label("FUNK", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true))
	_radio_list = VBoxContainer.new()
	_radio_list.name = "Zeilen"
	_radio_list.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_radio_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_radio_list)
	_apply_radio_geometry()


func _apply_radio_geometry() -> void:
	_radio_card.offset_left = -(MARGIN + WIDTH)
	_radio_card.offset_right = -MARGIN
	_radio_card.offset_bottom = -(MARGIN + _bottom_inset)
	_radio_card.offset_top = -(MARGIN + _bottom_inset)


# ---------------------------------------------------------------- Auftragskarte

func set_step(overline: String, title: String, steps: Array) -> void:
	_step_overline.text = overline.to_upper()
	_step_title.text = title
	STYLE.clear_children(_step_list)
	for entry: Variant in steps:
		var text: String = ""
		var done: bool = false
		var plain: bool = false
		if entry is Dictionary:
			text = String((entry as Dictionary).get("text", ""))
			done = bool((entry as Dictionary).get("done", false))
			plain = bool((entry as Dictionary).get("plain", false))
		else:
			text = String(entry)
		_step_list.add_child(_make_step_row(text, done, plain))
	_apply_step_state()


## plain = nur eine Textzeile ohne Kästchen (z. B. "Als Nächstes: ..."); Kästchen nur bei abhakbaren Schritten.
func _make_step_row(text: String, done: bool, plain: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not plain:
		var flag_size: int = FLAG_DONE_SIZE if done else FLAG_SIZE
		var flag := Panel.new()
		flag.name = "Haken"
		flag.custom_minimum_size = Vector2(flag_size, flag_size)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if done:
			flag.add_theme_stylebox_override("panel", STYLE.box(UiTokens.GREEN, UiTokens.GREEN, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
		else:
			flag.add_theme_stylebox_override("panel", STYLE.box(Color(UiTokens.SURFACE_1, 0.0), UiTokens.TEXT_MUTED, 1, Vector4.ZERO, UiTokens.RADIUS_CHIP))
		row.add_child(flag)
	var label: Label = STYLE.label(text, UiTokens.FONT_16, UiTokens.TEXT_MUTED if done else UiTokens.TEXT)
	label.name = "Text"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	return row


func set_step_collapsed(collapsed: bool) -> void:
	if collapsed == _step_collapsed:
		return
	_step_collapsed = collapsed
	_apply_step_state()
	step_collapsed_changed.emit(collapsed)


func is_step_collapsed() -> bool:
	return _step_collapsed


func step_toggle_button() -> Button:
	return _step_toggle


func step_title_text() -> String:
	return _step_title.text


func step_count() -> int:
	return _step_list.get_child_count()


func _apply_step_state() -> void:
	_step_list.visible = not _step_collapsed and _step_list.get_child_count() > 0
	_step_toggle.tooltip_text = "Auftrag ausklappen" if _step_collapsed else "Auftrag einklappen"
	_step_toggle.visible = _step_list.get_child_count() > 0 or _step_collapsed
	_step_toggle.icon = ICONS.get_icon("pfeil_unten")
	_step_toggle.flat = true
	# Ausgeklappt zeigt der Pfeil nach unten (wie in E1), eingeklappt nach oben: das Zeichen wird nur gedreht.
	_step_toggle.pivot_offset = _step_toggle.custom_minimum_size / 2.0
	_step_toggle.rotation = PI if _step_collapsed else 0.0


# ---------------------------------------------------------------- Schiffskarten

## compact = true: eine Zeile je Schiff "Name  ● Zustand · seats_compact" (ohne Sprit und Plätze); Eintragsschlüssel compact überschreibt.
func set_ships(entries: Array, compact: bool = false) -> void:
	STYLE.clear_children(_ships_box)
	_ship_cards.clear()
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var data: Dictionary = (entry as Dictionary).duplicate()
		if not data.has("compact"):
			data["compact"] = compact
		var id: String = String(data.get("id", ""))
		if id.is_empty() or _ship_cards.has(id):
			continue
		var card: PanelContainer = _make_ship_card(id, data)
		_ships_box.add_child(card)
		_ship_cards[id] = card


## Die Tafel der Schiffskarte (Größe nach Inhalt).
func ship_card(id: String) -> PanelContainer:
	return _ship_cards.get(id, null) as PanelContainer


## Der Knopf obendrauf (Klick, Rand).
func ship_button(id: String) -> Button:
	var card: PanelContainer = ship_card(id)
	return card.get_node_or_null("Klick") as Button if card != null else null


func ship_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: Variant in _ship_cards.keys():
		ids.append(String(id))
	return ids


## Schiffskarte: Tafel (PanelContainer, Größe nach Inhalt) mit einem durchsichtigen Knopf "Klick" obendrauf, der den Rand zeigt
## und das Anklicken annimmt. Der Rand der Karte (LINE) gehört dem Knopf.
func _make_ship_card(id: String, data: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Schiff_" + id
	card.custom_minimum_size = Vector2(WIDTH, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", STYLE.tile_box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0, Vector4.ZERO))
	var inner := MarginContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_left", UiTokens.SPACE_16)
	inner.add_theme_constant_override("margin_right", UiTokens.SPACE_16)
	inner.add_theme_constant_override("margin_top", UiTokens.SPACE_12)
	inner.add_theme_constant_override("margin_bottom", UiTokens.SPACE_12)
	card.add_child(inner)
	var column := VBoxContainer.new()
	column.name = "Inhalt"
	column.add_theme_constant_override("separation", GAP)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(column)
	var click := Button.new()
	click.name = "Klick"
	click.focus_mode = Control.FOCUS_NONE
	click.mouse_filter = Control.MOUSE_FILTER_STOP
	var clear: Color = Color(UiTokens.SURFACE_1, 0.0)
	click.add_theme_stylebox_override("normal", STYLE.box(clear, UiTokens.LINE, 1, Vector4.ZERO))
	click.add_theme_stylebox_override("hover", STYLE.box(clear, UiTokens.TEXT_DISABLED, 1, Vector4.ZERO))
	click.add_theme_stylebox_override("pressed", STYLE.box(Color(UiTokens.INK, 0.4), UiTokens.LINE, 1, Vector4.ZERO))
	click.add_theme_stylebox_override("hover_pressed", STYLE.box(Color(UiTokens.INK, 0.4), UiTokens.LINE, 1, Vector4.ZERO))
	click.pressed.connect(func() -> void:
		UiSound.play(UiSound.KLICK, self)
		ship_pressed.emit(id))
	card.add_child(click)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var compact: bool = bool(data.get("compact", false))
	var full_name: String = String(data.get("name", id))
	var shown_name: String = full_name
	# Paket C: Im engen Chip passt "Dropship 1 · Entermesser" nicht neben den Zustand; Typ dann als Tooltip. Eigene Namen bleiben ganz.
	if compact and full_name.begins_with("Dropship ") and full_name.contains(" · "):
		shown_name = full_name.get_slice(" · ", 0)
		click.tooltip_text = full_name
	var name_label: Label = STYLE.label(shown_name, UiTokens.FONT_20, UiTokens.TEXT, true)
	name_label.name = "Name"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	head.add_child(name_label)
	var state_box := HBoxContainer.new()
	state_box.add_theme_constant_override("separation", UiTokens.SPACE_4 + 2)
	state_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	state_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(state_box)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", STYLE.box(UiTokens.GREEN, UiTokens.GREEN, 0, Vector4.ZERO, UiTokens.RADIUS))
	state_box.add_child(dot)
	var state_text: String = String(data.get("state", ""))
	if compact and not String(data.get("seats_compact", "")).is_empty():
		state_text += " · " + String(data.get("seats_compact", ""))
	var state_label: Label = STYLE.label(state_text, UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	state_label.name = "Zustand"
	state_box.add_child(state_label)
	if compact:
		return card
	if data.has("fuel"):
		column.add_child(_make_fuel_row(float(data.get("fuel", 0)), float(data.get("fuel_max", 0))))
	var seats: String = String(data.get("seats_text", ""))
	if not seats.is_empty():
		var seats_row := HBoxContainer.new()
		seats_row.add_theme_constant_override("separation", GAP)
		seats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var caption: Label = STYLE.label("Plätze", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
		caption.custom_minimum_size = Vector2(52, 0)
		seats_row.add_child(caption)
		var seats_label: Label = STYLE.label(seats, UiTokens.FONT_16, UiTokens.TEXT)
		seats_label.name = "Plaetze"
		seats_label.clip_text = true
		seats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seats_row.add_child(seats_label)
		column.add_child(seats_row)
	return card


func _make_fuel_row(fuel: float, fuel_max: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Sprit"
	row.add_theme_constant_override("separation", GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption: Label = STYLE.label("Sprit", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	caption.custom_minimum_size = Vector2(52, 0)
	row.add_child(caption)
	var bar := ProgressBar.new()
	bar.name = "Balken"
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = maxf(fuel_max, 1.0)
	bar.value = clampf(fuel, 0.0, maxf(fuel_max, 1.0))
	bar.custom_minimum_size = Vector2(0, 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", STYLE.box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	bar.add_theme_stylebox_override("fill", STYLE.box(UiTokens.TEAL, UiTokens.TEAL, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	row.add_child(bar)
	var value_text: String = "%d / %d" % [int(fuel), int(fuel_max)] if fuel_max > 0.0 else str(int(fuel))
	var value_label: Label = STYLE.label(value_text, UiTokens.FONT_16, UiTokens.TEXT)
	value_label.name = "Wert"
	row.add_child(value_label)
	return row


# ---------------------------------------------------------------- Funk

## lines: {time, text}, Reihenfolge alt nach neu. Gezeigt werden die letzten drei, die neueste oben.
func set_radio_lines(lines: Array) -> void:
	STYLE.clear_children(_radio_list)
	_radio_texts.clear()
	var first: int = maxi(lines.size() - RADIO_LINES, 0)
	for i in range(lines.size() - 1, first - 1, -1):
		var entry: Variant = lines[i]
		if not (entry is Dictionary):
			continue
		var time_text: String = String((entry as Dictionary).get("time", ""))
		var text: String = String((entry as Dictionary).get("text", ""))
		_radio_texts.append(text)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTokens.SPACE_8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var time_label: Label = STYLE.label(time_text, UiTokens.FONT_16, UiTokens.TEXT_MUTED)
		time_label.name = "Zeit"
		row.add_child(time_label)
		var text_label: Label = STYLE.label(text, UiTokens.FONT_16, UiTokens.TEXT)
		text_label.name = "Text"
		text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text_label)
		_radio_list.add_child(row)
	_radio_card.visible = bool(_parts[PART_RADIO]) and not _radio_texts.is_empty()


## Die angezeigten Funktexte, neueste zuerst.
func radio_texts() -> Array[String]:
	return _radio_texts.duplicate()


## Funk steht bündig unten rechts; mit sichtbarem Band zusätzlich um die Bandhöhe nach oben.
func set_bottom_inset(px: int) -> void:
	_bottom_inset = maxi(px, 0)
	_apply_radio_geometry()


func bottom_inset() -> int:
	return _bottom_inset


# ---------------------------------------------------------------- Teile

func set_part_visible(part: String, show_part: bool) -> void:
	if not _parts.has(part):
		return
	_parts[part] = show_part
	_step_card.visible = bool(_parts[PART_STEP])
	_ships_box.visible = bool(_parts[PART_SHIPS])
	_radio_card.visible = bool(_parts[PART_RADIO]) and not _radio_texts.is_empty()


func part_visible(part: String) -> bool:
	return bool(_parts.get(part, false))


func step_card() -> Control:
	return _step_card


func ships_box() -> Control:
	return _ships_box


func radio_card() -> Control:
	return _radio_card

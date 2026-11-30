class_name UiShellPeople
extends VBoxContainer
## Leute-Karten (Paket O5a-2, Entwurf E1): Kärtchen 240 x 56 mit Porträt 40 x 40, Name und Statuszeile, unten links über der Karte.
## Bis sechs Karten untereinander, darüber wird gescrollt. Gewählte Karte: Grund SURFACE_3 und Eckwinkel in AMBER.
##
## set_people(entries)    Einträge {id, name, status, portrait}; portrait = Texture2D oder leer (dann Initialen als Platzhalter).
## set_selected(id)       Wählt eine Karte (leer = keine). Ruft person_pressed NICHT auf.
## Signal person_pressed(id)   Klick auf eine Karte.
## set_title(text)        Überschrift (Standard "Leute in der Basis"), leer = ohne Überschrift.
## Lage bestimmt der Aufrufer (links Leistenbreite + 16, unten 16; mit Band unten 136). Nur die Karten nehmen Klicks.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const CORNERS: GDScript = preload("res://scripts/ui/components/ui_selection_corners.gd")

signal person_pressed(id: String)

const CARD_SIZE: Vector2 = Vector2(240, 56)
const PORTRAIT: int = 40
const CARD_GAP: int = 6
const MAX_VISIBLE: int = 6

var _title_label: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _entries: Array[Dictionary] = []
var _cards: Dictionary = {}
var _selected: String = ""
var _corners: Control = null


func _init() -> void:
	name = "UiShellPeople"
	add_theme_constant_override("separation", CARD_GAP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var chip := PanelContainer.new()
	chip.name = "Ueberschrift"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", STYLE.box(UiTokens.INK, UiTokens.INK, 0, Vector4(UiTokens.SPACE_8, 2, UiTokens.SPACE_8, 2)))
	add_child(chip)
	_title_label = STYLE.label("LEUTE IN DER BASIS", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	chip.add_child(_title_label)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "Karten"
	_list.add_theme_constant_override("separation", CARD_GAP)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_list)
	_update_scroll_size()


func set_title(text: String) -> void:
	_title_label.text = text.to_upper()
	_title_label.get_parent().visible = not text.is_empty()


func set_people(entries: Array) -> void:
	_remove_corners()
	STYLE.clear_children(_list)
	_cards.clear()
	_entries.clear()
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var data: Dictionary = entry
		var id: String = String(data.get("id", ""))
		if id.is_empty() or _cards.has(id):
			continue
		_entries.append(data)
		var card: Button = _make_card(id, String(data.get("name", id)), String(data.get("status", "")), data.get("portrait", null))
		_list.add_child(card)
		_cards[id] = card
	if not _cards.has(_selected):
		_selected = ""
	_update_scroll_size()
	_refresh_selection()


func person_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in _entries:
		ids.append(String(entry.get("id", "")))
	return ids


func card(id: String) -> Button:
	return _cards.get(id, null) as Button


func selected_id() -> String:
	return _selected


func set_selected(id: String) -> void:
	_selected = id if _cards.has(id) else ""
	_refresh_selection()


## Ob die Liste scrollt (mehr als sechs Karten).
func is_scrollable() -> bool:
	return _entries.size() > MAX_VISIBLE


func scroll_container() -> ScrollContainer:
	return _scroll


func _update_scroll_size() -> void:
	var visible_count: int = clampi(_entries.size(), 1, MAX_VISIBLE)
	_scroll.custom_minimum_size = Vector2(CARD_SIZE.x, visible_count * CARD_SIZE.y + (visible_count - 1) * CARD_GAP)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if is_scrollable() else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = not _entries.is_empty()


func _make_card(id: String, person_name: String, status: String, portrait: Variant) -> Button:
	var button := Button.new()
	button.name = "Karte_" + id
	button.custom_minimum_size = CARD_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: _on_card_pressed(id))
	var row := HBoxContainer.new()
	row.name = "Inhalt"
	row.add_theme_constant_override("separation", UiTokens.SPACE_8 + 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UiTokens.SPACE_8
	row.offset_right = -(UiTokens.SPACE_8 + 2)
	button.add_child(row)
	row.add_child(_make_portrait(person_name, portrait))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var name_label: Label = STYLE.label(person_name, UiTokens.FONT_16, UiTokens.TEXT, true)
	name_label.name = "Name"
	name_label.clip_text = true
	texts.add_child(name_label)
	var status_label: Label = STYLE.label(status, UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	status_label.name = "Status"
	status_label.clip_text = true
	texts.add_child(status_label)
	_style_card(button, false)
	return button


func _make_portrait(person_name: String, portrait: Variant) -> Control:
	if portrait is Texture2D:
		var picture := TextureRect.new()
		picture.name = "Portraet"
		picture.texture = portrait as Texture2D
		picture.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return picture
	var frame := PanelContainer.new()
	frame.name = "Portraet"
	frame.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", STYLE.box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0))
	var initials: Label = STYLE.label(initials_of(person_name), UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(initials)
	return frame


## Anfangsbuchstaben der ersten beiden Wörter ("Anja Voss" = "AV").
static func initials_of(person_name: String) -> String:
	var result: String = ""
	for part: String in person_name.split(" ", false):
		result += part.substr(0, 1).to_upper()
		if result.length() >= 2:
			break
	return result


func _style_card(button: Button, selected: bool) -> void:
	var fill: Color = UiTokens.SURFACE_3 if selected else UiTokens.SURFACE_1
	var margin: Vector4 = Vector4.ZERO
	button.add_theme_stylebox_override("normal", STYLE.tile_box(fill, UiTokens.LINE, 1, margin))
	button.add_theme_stylebox_override("hover", STYLE.tile_box(UiTokens.SURFACE_3, UiTokens.TEXT_DISABLED, 1, margin))
	var pressed: StyleBoxFlat = STYLE.box(UiTokens.INK, UiTokens.LINE, 1, margin)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)


func _refresh_selection() -> void:
	for id: String in _cards.keys():
		_style_card(_cards[id] as Button, id == _selected)
	_remove_corners()
	if _selected.is_empty() or not _cards.has(_selected):
		return
	var target: Button = _cards[_selected]
	_corners = CORNERS.new().configure(10, 2, 3).attach(target)
	# Nicht ueber anderen Fenstern zeichnen (ein offenes Geraet verdeckt Karte und Winkel gemeinsam).
	_corners.z_index = 0


func _remove_corners() -> void:
	if _corners != null and is_instance_valid(_corners):
		_corners.queue_free()
	_corners = null


func selection_corners() -> Control:
	return _corners


func _on_card_pressed(id: String) -> void:
	UiSound.play(UiSound.KLICK, self)
	person_pressed.emit(id)

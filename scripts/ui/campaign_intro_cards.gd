extends CanvasLayer
## Usability E2 (05.12.2026, docs/tasks/USABILITY_M1_PAKET_E_2026_12_05.md): kurze Einführung beim Start einer neuen Kampagne.
## Vier Textkarten (wer bin ich, wo bin ich, wer sind meine Leute, was ist das erste Ziel) mit "Weiter" und "Überspringen".
## Reine Anzeige: Namen und Porträts der zwei Startleute kommen vom Aufrufer aus dem Kader; die Karte speichert nichts.
signal finished(skipped: bool)

const TACTICAL_UI_THEME_SCRIPT: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const PORTRAIT_CATALOG: GDScript = preload("res://scripts/meta/portrait_identity_catalog.gd")
const PANEL_WIDTH: float = 760.0
const IMAGE_HEIGHT: float = 300.0
const IMAGES := {
	"commander": "res://Assets/curated/main_menu/hauptmenue_vor_dem_aufbruch_20261129.png",
	"world": "res://Assets/curated/main_menu/hauptmenue_rampe_mond_20261129.webp",
	"first_job": "res://Assets/curated/main_menu/frontier_outpost_main_20261101.png",
}

var _root: Control
var _image: TextureRect
var _people_row: HBoxContainer
var _step_label: Label
var _title_label: Label
var _body_label: Label
var _next_button: Button
var _skip_button: Button
var _cards: Array = []
var _index: int = 0
var _open: bool = false


func _ready() -> void:
	name = "CampaignIntroCards"
	layer = 1040
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = _open


## people: [{name, role, portrait_id, portrait_path}] in Kaderreihenfolge (Truppführung zuerst, dann Pilot).
static func build_cards(people: Array) -> Array:
	var leader: Dictionary = Dictionary(people[0]) if people.size() > 0 else {}
	var pilot: Dictionary = Dictionary(people[1]) if people.size() > 1 else {}
	var leader_name: String = String(leader.get("name", "Deine Truppführerin"))
	var pilot_name: String = String(pilot.get("name", "Dein Pilot"))
	return [
		{"id": "commander", "title": "Du bist Commander",
			"body": "Du führst eine kleine freie Einsatzgruppe. Du nimmst Aufträge an, rüstest deine Leute aus und gibst im Einsatz die Befehle. Du versuchst zu wachsen, größer zu werden, bessere Aufträge anzunehmen und dir einen Namen im Universum zu erarbeiten."},
		{"id": "world", "title": "Eure Heimatbasis",
			"body": "Eure Basis liegt auf einem Mond am Rand des besiedelten Raums. Von hier startet euer Dropship, ein Entermesser, zu jedem Auftrag. Polisa, eine freie Raumstation im Orbit von Eldaron, kauft Daten und Waren.\nDie Welt läuft weiter, solange du nicht pausierst."},
		{"id": "people", "title": "Deine Leute", "people": people.slice(0, 2),
			"body": "%s führt deinen Trupp am Boden. Sie hat früher die Sicherheit eines Docks geleitet und hält ihre Leute zusammen.\n%s fliegt das Dropship und bringt alle wieder nach Hause.\nMit jedem Einsatz sammeln die beiden Erfahrung. Später kommen neue Leute dazu." % [leader_name, pilot_name]},
		{"id": "first_job", "title": "Euer erster Auftrag",
			"body": "Im Aschental auf dem Mond Neralis ist ein Satellit abgestürzt. Bergt seine Daten und bringt den Datenträger zur Verwaltung von Polisa. Dort wird er hochgeladen, und ihr bekommt eure Belohnung.\nDie Hinweiskarte führt dich Schritt für Schritt durch den ersten Auftrag."},
	]


func show_intro(people: Array) -> void:
	_build()
	_cards = build_cards(people)
	_index = 0
	_open = true
	_root.visible = true
	_render()
	UiMotion.fade_in(_root)
	_next_button.grab_focus.call_deferred()


func is_open() -> bool:
	return _open


func next_card() -> void:
	if not _open:
		return
	if _index >= _cards.size() - 1:
		_close(false)
		return
	_index += 1
	_render()


func skip() -> void:
	_close(true)


## Für Prüfer und Aufnahme: was gerade zu sehen ist.
func get_snapshot() -> Dictionary:
	return {"open": _open, "visible": _root != null and _root.visible, "index": _index, "count": _cards.size(),
		"title": _title_label.text if _title_label != null else "", "body": _body_label.text if _body_label != null else "",
		"next": _next_button.text if _next_button != null else "", "skip_visible": _skip_button != null and _skip_button.is_visible_in_tree(),
		"portraits": _people_row.get_child_count() if _people_row != null and _people_row.visible else 0}


func _close(skipped: bool) -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	finished.emit(skipped)


func _render() -> void:
	var card: Dictionary = _cards[_index]
	_step_label.text = "Einführung · %d von %d" % [_index + 1, _cards.size()]
	_title_label.text = String(card.get("title", ""))
	_body_label.text = String(card.get("body", ""))
	_next_button.text = "Los geht's" if _index == _cards.size() - 1 else "Weiter"
	_skip_button.visible = _index < _cards.size() - 1
	for child in _people_row.get_children():
		_people_row.remove_child(child)
		child.queue_free()
	var people: Array = Array(card.get("people", []))
	_people_row.visible = not people.is_empty()
	_image.visible = people.is_empty()
	if people.is_empty():
		var path: String = String(IMAGES.get(String(card.get("id", "")), ""))
		_image.texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
		_image.visible = _image.texture != null
	for person_variant in people:
		_people_row.add_child(_person_tile(Dictionary(person_variant)))


func _person_tile(person: Dictionary) -> Control:
	var tile := VBoxContainer.new()
	tile.name = "Person_" + String(person.get("name", "")).replace(" ", "_")
	tile.add_theme_constant_override("separation", UiTokens.SPACE_8)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.custom_minimum_size = Vector2(200, 240)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture = PORTRAIT_CATALOG.load_texture(String(person.get("portrait_id", "")), String(person.get("portrait_path", "")))
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(portrait)
	var name_label := _label("Name", String(person.get("name", "")), UiTokens.FONT_20, UiTokens.TEXT, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(name_label)
	var role_label := _label("Role", String(person.get("role", "")), UiTokens.FONT_16, UiTokens.TEXT_MUTED, false)
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(role_label)
	return tile


func _build() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "IntroRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(UiTokens.INK, 0.86)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "IntroPanel"
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.add_theme_stylebox_override("panel", TACTICAL_UI_THEME_SCRIPT.new_shadow_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_24, UiTokens.SPACE_24, UiTokens.SPACE_24, UiTokens.SPACE_24), UiTokens.RADIUS, 20, 6, 0.45))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "IntroBox"
	box.add_theme_constant_override("separation", UiTokens.SPACE_12)
	panel.add_child(box)
	_step_label = _label("StepLabel", "", UiTokens.FONT_16, UiTokens.TEXT_MUTED, false)
	box.add_child(_step_label)
	_image = TextureRect.new()
	_image.name = "CardImage"
	_image.custom_minimum_size = Vector2(0, IMAGE_HEIGHT)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_image)
	_people_row = HBoxContainer.new()
	_people_row.name = "PeopleRow"
	_people_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_people_row.add_theme_constant_override("separation", UiTokens.SPACE_24)
	_people_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_people_row)
	_title_label = _label("CardTitle", "", UiTokens.FONT_34, UiTokens.AMBER, true)
	box.add_child(_title_label)
	_body_label = _label("CardBody", "", UiTokens.FONT_20, UiTokens.TEXT, false)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size = Vector2(PANEL_WIDTH - 2.0 * UiTokens.SPACE_24, 0.0)
	box.add_child(_body_label)
	var row := HBoxContainer.new()
	row.name = "ButtonRow"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", UiTokens.SPACE_16)
	box.add_child(row)
	_skip_button = Button.new()
	_skip_button.name = "SkipButton"
	_skip_button.text = "Überspringen"
	_skip_button.custom_minimum_size = Vector2(180.0, UiTokens.H_PRIMARY)
	_skip_button.set_meta("global_button_sfx_force", true)
	TACTICAL_UI_THEME_SCRIPT.style_command_button(_skip_button, "secondary")
	_skip_button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	_skip_button.pressed.connect(skip)
	row.add_child(_skip_button)
	_next_button = Button.new()
	_next_button.name = "NextButton"
	_next_button.text = "Weiter"
	_next_button.custom_minimum_size = Vector2(200.0, UiTokens.H_PRIMARY)
	_next_button.focus_mode = Control.FOCUS_ALL
	_next_button.set_meta("global_button_sfx_force", true)
	TACTICAL_UI_THEME_SCRIPT.style_command_button(_next_button, "command")
	_next_button.add_theme_font_override("font", UiTokens.font_heading())
	_next_button.add_theme_font_size_override("font_size", UiTokens.FONT_20)
	_next_button.pressed.connect(next_card)
	row.add_child(_next_button)


func _label(label_name: String, text: String, size: int, color: Color, heading: bool) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text
	label.add_theme_font_override("font", UiTokens.font_heading() if heading else UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	label.add_theme_font_size_override("font_size", maxi(size, UiTokens.FONT_14))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		next_card()
	elif key_event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		skip()

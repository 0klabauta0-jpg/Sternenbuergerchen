class_name UiTerminalPanel
extends PanelContainer
## Terminal-Baustein (Paket O12): ein einheitlicher Rahmen fuer Frachtaufzug, Haendler, Werkstatt und Tanken.
## Leitidee: Bildschirm im Spiel, TERMINAL_TEXT auf TERMINAL_BG. Farben nur fuers Terminal; Amber nur fuer den einen Hauptknopf.
##
## Aufbau (von oben): Kopf (Name des Geraets, Unterzeile, Status rechts, X-Knopf) - Reiterzeile (optional) - Inhaltsbereich (scrollt, Abschnitte mit
## section_label) - Fusszeile mit den Aktionen (nur sichtbar, wenn mindestens eine Aktion sichtbar ist; refresh_footer()).
## Keine Linie an Nicht-Anklickbarem: Abschnitte trennt Abstand, Karten ein heller Grund (style_card).
##
## Benutzung:   var terminal := UiTerminalPanel.new(); add_child(terminal)
##              terminal.set_device_name("Frachtaufzug · Landepad 1"); terminal.content().add_child(...); terminal.footer().add_child(...)
## Eingebettet (Standard): das Fenster des Rahmens (UiShellDrawer) liefert Titel, Schliessen und Esc; der Baustein zeigt nur Kopfzeile ohne
## Schliessen-Knopf. set_standalone(true): eigenes Schliessen ("Schliessen", Signal close_requested), Esc schliesst, Oeffnen/Schliessen ueber UiMotion.

## Reiterzeile (TerminalTabs, nur wenn set_tabs mehr als einen Reiter bekommt): Inhalt nur des gewaehlten Geraets.
## Der Baustein blendet nichts selbst aus; der Besitzer haengt je Reiter einen Behaelter ein und schaltet ihn bei tab_changed.
signal close_requested
signal tab_changed(id: String)
## Die Mindesthoehe des Inhalts hat sich geaendert (neue Zeilen, Reiterwechsel): der Besitzer darf fit_to_height neu rufen.
signal content_changed

const TUI: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const ICON_DIR: String = "res://Assets/curated/ui_icons/"
const SCROLL_MIN: Vector2 = Vector2(270, 240)
const CLOSE_NAME: String = "TerminalClose"
const TABS_NAME: String = "TerminalTabs"
## Gedaempfter Text im Terminal (Bezeichnungen, Hinweise, Kennzeile): nie unter 0,85 - lesbar, aber klar leiser als der volle Wert.
const MUTED_ALPHA: float = 0.85

var _tabs: HBoxContainer
var _tabs_gap: Control
var _tab_buttons: Dictionary = {}
var _tab_id: String = ""
var _standalone: bool = false
var _title: Label
var _subtitle: Label
var _status_slot: HBoxContainer
var _close_button: Button
var _scroll: ScrollContainer
var _content: VBoxContainer
var _footer: HBoxContainer


func _init() -> void:
	name = "UiTerminalPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", TUI.new_box(UiTokens.TERMINAL_BG, UiTokens.TERMINAL_BG, 0,
		Vector4(UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12)))
	var column := VBoxContainer.new()
	column.name = "TerminalColumn"
	column.add_theme_constant_override("separation", UiTokens.SPACE_12)
	add_child(column)
	var head := HBoxContainer.new()
	head.name = "TerminalHead"
	head.add_theme_constant_override("separation", UiTokens.SPACE_8)
	column.add_child(head)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	_title = style_label(Label.new(), UiTokens.FONT_26, false, true)
	_title.name = "TerminalTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_title.clip_text = true
	names.add_child(_title)
	_subtitle = style_label(Label.new(), UiTokens.FONT_14, true)
	_subtitle.name = "TerminalSubtitle"
	_subtitle.add_theme_color_override("font_color", Color(UiTokens.TERMINAL_TEXT, MUTED_ALPHA))
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	_subtitle.clip_text = true
	names.add_child(_subtitle)
	_status_slot = HBoxContainer.new()
	_status_slot.name = "TerminalStatus"
	_status_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status_slot)
	# Schliessen: quadratischer X-Knopf (Zeichen schliessen.svg) in Terminalfarbe, wie im Geraet der Smart-Mobile-Tafel.
	_close_button = Button.new()
	_close_button.name = CLOSE_NAME
	_close_button.tooltip_text = "Schließen"
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_button(_close_button, false, true)
	_close_button.custom_minimum_size = Vector2(UiTokens.H_COMPACT, UiTokens.H_COMPACT)
	_close_button.icon = icon("schliessen")
	_close_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_button.expand_icon = false
	_close_button.add_theme_constant_override("icon_max_width", 16)
	for color_name: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		_close_button.add_theme_color_override(color_name, UiTokens.TERMINAL_TEXT)
	_close_button.add_theme_color_override("icon_disabled_color", Color(UiTokens.TERMINAL_TEXT, 0.55))
	_close_button.visible = false
	_close_button.pressed.connect(_on_close_pressed)
	head.add_child(_close_button)
	_tabs = HBoxContainer.new()
	_tabs.name = TABS_NAME
	_tabs.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_tabs.visible = false
	column.add_child(_tabs)
	# Abstand Reiter -> Inhalt: SPACE_16 (Spalte hat SPACE_12, dazu eine Luecke von 4 px, nur mit Reitern).
	_tabs_gap = Control.new()
	_tabs_gap.name = "TerminalTabsGap"
	_tabs_gap.custom_minimum_size = Vector2(0, UiTokens.SPACE_4)
	_tabs_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs_gap.visible = false
	column.add_child(_tabs_gap)
	_scroll = ScrollContainer.new()
	_scroll.name = "TerminalScroll"
	_scroll.custom_minimum_size = SCROLL_MIN
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	style_scrollbar(_scroll)
	column.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.name = "TerminalContent"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", UiTokens.SPACE_12)
	# Inhalt mit Rand rechts: der Rollbalken (8 px) hat 8 px Abstand zum Text, aber nur solange er zu sehen ist.
	var content_margin := MarginContainer.new()
	content_margin.name = "TerminalContentMargin"
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_child(_content)
	_scroll.add_child(content_margin)
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	bar.visibility_changed.connect(func() -> void: content_margin.add_theme_constant_override("margin_right", UiTokens.SPACE_16 if bar.visible else 0))
	_content.minimum_size_changed.connect(func() -> void: content_changed.emit())
	_footer = HBoxContainer.new()
	_footer.name = "TerminalFooter"
	_footer.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_footer.visible = false
	column.add_child(_footer)
	visibility_changed.connect(_on_visibility_changed)


# --- Reiter -----------------------------------------------------------------------------------------------

## items: [[id, Titel], ...]. Eine Zeile mit Reiterknoepfen (Knoten "Tab_<id>"); mit weniger als zwei Reitern bleibt die Zeile weg.
## Die Wahl bleibt, wenn ihr Reiter noch vorhanden ist, sonst gilt der erste.
func set_tabs(items: Array) -> void:
	var signature: String = JSON.stringify(items)
	if _tabs.has_meta("signature") and String(_tabs.get_meta("signature")) == signature:
		return
	_tabs.set_meta("signature", signature)
	for child: Node in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_tab_buttons.clear()
	for item: Variant in items:
		var tab_id: String = String(Array(item)[0])
		var button := Button.new()
		button.name = "Tab_" + tab_id
		button.text = String(Array(item)[1])
		button.toggle_mode = true
		button.custom_minimum_size.y = UiTokens.H_COMPACT
		style_tab(button)
		button.pressed.connect(_on_tab_pressed.bind(tab_id))
		_tabs.add_child(button)
		_tab_buttons[tab_id] = button
	_tabs.visible = items.size() > 1
	_tabs_gap.visible = _tabs.visible
	if not _tab_buttons.has(_tab_id):
		_tab_id = String(Array(items[0])[0]) if not items.is_empty() else ""
	_mark_tab()


func select_tab(id: String) -> void:
	if _tab_buttons.has(id) and id != _tab_id:
		_tab_id = id
		_mark_tab()
		tab_changed.emit(id)


func current_tab() -> String:
	return _tab_id


func tabs_row() -> HBoxContainer:
	return _tabs


func _mark_tab() -> void:
	for tab_id: String in _tab_buttons:
		(_tab_buttons[tab_id] as Button).set_pressed_no_signal(tab_id == _tab_id)


func _on_tab_pressed(id: String) -> void:
	if id == _tab_id:
		_mark_tab()
		return
	select_tab(id)


# --- Teile ------------------------------------------------------------------------------------------------

func content() -> VBoxContainer:
	return _content


func footer() -> HBoxContainer:
	return _footer


func scroll() -> ScrollContainer:
	return _scroll


func title_label() -> Label:
	return _title


func subtitle_label() -> Label:
	return _subtitle


func close_button() -> Button:
	return _close_button


## Kopf: Name des Geraets (z. B. "Frachtaufzug · Landepad 1") und kleine Unterzeile (leer = ausgeblendet).
func set_device_name(device: String, sub: String = "") -> void:
	_title.text = device
	_subtitle.text = sub
	_subtitle.visible = not sub.is_empty()


## Einen Knoten (z. B. die Kredit-Anzeige) in den Status rechts im Kopf legen; er behaelt seinen Namen.
func set_status_node(node: Control) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	_status_slot.add_child(node)


func set_standalone(enabled: bool) -> void:
	_standalone = enabled
	_close_button.visible = enabled
	set_process_input(enabled)


func is_standalone() -> bool:
	return _standalone


## Hoehe so, dass die Fusszeile direkt unter dem Inhalt steht, wenn dieser kurz ist: der Inhaltsbereich ist so hoch wie sein Inhalt
## (mindestens 96 px), aber hoechstens so hoch, dass das ganze Terminal in max_height passt; ist der Inhalt laenger, scrollt er.
func fit_to_height(max_height: float) -> void:
	var overhead: float = get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var wanted: float = clampf(_content.get_combined_minimum_size().y, 96.0, maxf(max_height - overhead, 96.0))
	if not is_equal_approx(_scroll.custom_minimum_size.y, wanted):
		_scroll.custom_minimum_size.y = wanted


## Hoehe des Terminals, wenn der Inhalt ganz zu sehen ist (Kopf, Reiter, Inhalt, Fusszeile, Rand).
func natural_height() -> float:
	return get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y + maxf(_content.get_combined_minimum_size().y, 96.0)


## Fusszeile nur zeigen, wenn mindestens eine Aktion in ihr sichtbar ist (sonst bleibt eine leere Leiste stehen).
func refresh_footer() -> void:
	var any_visible := false
	for child: Node in _footer.get_children():
		if child is Control and (child as Control).visible:
			any_visible = true
			break
	_footer.visible = any_visible


## Oeffnen und Schliessen ueber UiMotion (T_150 hinein, T_100 hinaus). Mit "Bewegungen reduzieren" sofort.
func open_terminal() -> void:
	UiMotion.appear(self, Vector2(0.0, UiTokens.SPACE_8))


func close_terminal() -> void:
	UiMotion.disappear(self, Vector2(0.0, UiTokens.SPACE_8))


func _on_close_pressed() -> void:
	close_requested.emit()


func _on_visibility_changed() -> void:
	# Nur das eigenstaendige Terminal blendet sich beim Aufgehen ein; im Fenster des Rahmens oeffnet dieses (UiShellDrawer).
	if _standalone and is_visible_in_tree() and not UiMotion.is_moving(self):
		UiMotion.appear(self, Vector2(0.0, UiTokens.SPACE_8))


## Esc schliesst das eigenstaendige Terminal. Wie im UiShellDrawer in _input (das Spielmenue fangt Esc auch in _input ab; die
## Ueberlagerung liegt spaeter im Baum und kommt vorher dran). Ist das Spielmenue offen, gehoert Esc ihm.
func _input(event: InputEvent) -> void:
	if not _standalone or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_ESCAPE:
		return
	var menu: Node = get_tree().root.get_node_or_null("GlobalEscapeMenu")
	if menu != null and menu.has_method("is_overlay_open") and bool(menu.call("is_overlay_open")):
		return
	get_viewport().set_input_as_handled()
	close_requested.emit()


# --- Stil (statisch, damit Bildschirme im Terminal ihre eigenen Knoepfe und Texte einfaerben) -------------------

## Text im Terminal: TERMINAL_TEXT (muted = gedaempft), Barlow; heading = Barlow Condensed. Grosse Schrift nur aus UiTokens.FONT_*.
static func style_label(label: Label, font_size: int = UiTokens.FONT_16, muted: bool = false, heading: bool = false) -> Label:
	label.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD) if heading else UiTokens.font_body(UiTokens.WEIGHT_REGULAR))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(UiTokens.TERMINAL_TEXT, MUTED_ALPHA) if muted else UiTokens.TERMINAL_TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Abschnittsueberschrift im Inhaltsbereich: Barlow Condensed, FONT_16, GROSSBUCHSTABEN, Color(TERMINAL_TEXT, 0,75), ohne Rand.
## Klar kleiner als der Geraetename (FONT_26) und klar etwas anderes als ein Knopf.
static func section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	style_label(label, UiTokens.FONT_16, false, true)
	label.add_theme_color_override("font_color", Color(UiTokens.TERMINAL_TEXT, 0.75))
	return label


## Hinweistext (FONT_14, Kontrast 0,85): Sperrgruende, Notizen.
static func style_hint(label: Label) -> Label:
	style_label(label, UiTokens.FONT_14)
	label.add_theme_color_override("font_color", Color(UiTokens.TERMINAL_TEXT, MUTED_ALPHA))
	return label


## Schmaler Rollbalken im Terminalstil (Laufbahn leer, Griff gedaempft, beim Ueberfahren heller).
static func style_scrollbar(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = UiTokens.SPACE_8
	bar.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	bar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())
	bar.add_theme_stylebox_override("grabber", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.35), Color(UiTokens.TERMINAL_TEXT, 0.0), 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	bar.add_theme_stylebox_override("grabber_highlight", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.6), Color(UiTokens.TERMINAL_TEXT, 0.0), 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	bar.add_theme_stylebox_override("grabber_pressed", TUI.new_box(UiTokens.TERMINAL_TEXT, Color(UiTokens.TERMINAL_TEXT, 0.0), 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))


## Leeres Zeichen: blendet die Standardpfeile eines Zahlenfelds aus (die Mengenwahl hat eigene Minus-/Plus-Knoepfe, stepper()).
static var _blank_icon: ImageTexture = null

static func blank_icon() -> ImageTexture:
	if _blank_icon == null:
		var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		image.fill(Color(0, 0, 0, 0))
		_blank_icon = ImageTexture.create_from_image(image)
	return _blank_icon


## Zeichen aus Assets/curated/ui_icons (weisse Striche; Farbe ueber modulate oder icon_*_color). Null, wenn nicht ladbar.
static func icon(id: String) -> Texture2D:
	var path: String = ICON_DIR + id + ".svg"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Zeichenflaeche (TextureRect) in Terminalfarbe; size = Kantenlaenge.
static func icon_rect(id: String, size: int, alpha: float = 1.0) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = icon(id)
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.modulate = Color(UiTokens.TERMINAL_TEXT, alpha)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Wertzeile: Bezeichnung links (gedaempft), Wert rechts (voll). Gibt die Zeile zurueck; der Wert ist rowschild "Value" (set_row_value).
static func value_row(label_text: String, value_text: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	var left := style_label(Label.new(), UiTokens.FONT_16, true)
	left.text = label_text
	left.name = "Label"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var right := style_label(Label.new(), UiTokens.FONT_16)
	right.text = value_text
	right.name = "Value"
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(right)
	return row


static func row_value(row: HBoxContainer) -> Label:
	return row.get_node("Value") as Label


## Balken (Treibstoff): schmal, Laufbahn neutral, Fuellung TERMINAL_TEXT, ohne Prozentzahl.
static func style_bar(bar: ProgressBar) -> void:
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10.0
	bar.add_theme_stylebox_override("background", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.15), Color(UiTokens.TEXT, 0.0), 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
	bar.add_theme_stylebox_override("fill", TUI.new_box(UiTokens.TERMINAL_TEXT, Color(UiTokens.TEXT, 0.0), 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))


## Reiterknopf: inaktiv ohne Rand und ohne Flaeche (Schrift 0,7); aktiv = Flaeche Color(TERMINAL_TEXT, 0,15) und Unterstrich 2 px
## in TERMINAL_TEXT (kein Amber). Ueberfahren: leichte Flaeche.
static func style_tab(button: Button) -> void:
	var margin := Vector4(UiTokens.SPACE_12, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)
	button.focus_mode = Control.FOCUS_NONE
	var clear := Color(UiTokens.TEXT, 0.0)
	var idle: StyleBoxFlat = TUI.new_box(clear, clear, 0, margin)
	var hover: StyleBoxFlat = TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.08), clear, 0, margin)
	var selected: StyleBoxFlat = TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.15), UiTokens.TERMINAL_TEXT, 0, margin)
	selected.border_width_bottom = 2
	button.add_theme_stylebox_override("normal", idle)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", selected)
	button.add_theme_stylebox_override("hover_pressed", selected)
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	var dim: Color = Color(UiTokens.TERMINAL_TEXT, 0.7)
	button.add_theme_color_override("font_color", dim)
	button.add_theme_color_override("font_hover_color", UiTokens.TERMINAL_TEXT)
	button.add_theme_color_override("font_focus_color", dim)
	button.add_theme_color_override("font_pressed_color", UiTokens.TERMINAL_TEXT)
	button.add_theme_color_override("font_hover_pressed_color", UiTokens.TERMINAL_TEXT)


## Knopf im Terminal. Normal: heller Terminalgrund mit Rand; primary = der eine amberfarbene Hauptknopf (Schrift INK).
## Ueberfahren heller, gedrueckt dunkler mit 3 px oberem Rand, gesperrt gedaempft. Kein Leuchten, kein Verlauf.
static func style_button(button: Button, primary: bool = false, compact_margin: bool = false) -> void:
	var side: int = UiTokens.SPACE_4 if compact_margin else UiTokens.SPACE_12
	var margin := Vector4(side, UiTokens.SPACE_4, side, UiTokens.SPACE_4)
	var edge := Color(UiTokens.TERMINAL_TEXT, 0.35)
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	if primary:
		normal = TUI.new_box(UiTokens.AMBER, UiTokens.AMBER, 1, margin)
		hover = TUI.new_box(UiTokens.AMBER.lightened(0.12), UiTokens.AMBER, 1, margin)
		pressed = TUI.new_box(UiTokens.AMBER.darkened(0.15), UiTokens.AMBER, 1, margin)
	else:
		# Flaechen neutral (heller Grund aus TEXT), nicht gruen eingefaerbt; nur Schrift und Rand tragen TERMINAL_TEXT.
		# Knopf: nur Rand, keine Flaeche (Auswahlfelder haben Flaeche + Pfeil, so sind beide unterscheidbar).
		normal = TUI.new_box(Color(UiTokens.TEXT, 0.0), edge, 1, margin)
		hover = TUI.new_box(Color(UiTokens.TEXT, 0.12), Color(UiTokens.TERMINAL_TEXT, 0.7), 1, margin)
		pressed = TUI.new_box(UiTokens.TERMINAL_BG, Color(UiTokens.TERMINAL_TEXT, 0.7), 1, margin)
	pressed.border_width_top = 3
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	# Gesperrt: kein Rand, nur gedimmter Text (eine Linie nur an Anklickbarem).
	button.add_theme_stylebox_override("disabled", TUI.new_box(Color(UiTokens.TEXT, 0.03), Color(UiTokens.TERMINAL_TEXT, 0.0), 0, margin))
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	var ink: Color = UiTokens.INK if primary else UiTokens.TERMINAL_TEXT
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, ink)
	button.add_theme_color_override("font_disabled_color", Color(UiTokens.TERMINAL_TEXT, 0.55))
	button.custom_minimum_size.y = UiTokens.H_PRIMARY if primary else UiTokens.H_NORMAL


## Karte im Terminal: nur Grund (neutral, nicht gruen), kein Rand. selected = Rand in TERMINAL_TEXT, 2 px (Auswahl; Amber gehoert dem Hauptknopf).
static func style_card(card: PanelContainer, selected: bool = false, selectable: bool = false) -> void:
	var margin := Vector4(UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12)
	if selected:
		card.add_theme_stylebox_override("panel", TUI.new_box(Color(UiTokens.TEXT, 0.06), UiTokens.TERMINAL_TEXT, 2, margin))
	elif selectable:
		# Waehlbar (nicht gesperrt): Rand 0,35 - eine Linie nur an Anklickbarem; gesperrte Karten bleiben nur Flaeche.
		card.add_theme_stylebox_override("panel", TUI.new_box(Color(UiTokens.TEXT, 0.05), Color(UiTokens.TERMINAL_TEXT, 0.35), 1, margin))
	else:
		card.add_theme_stylebox_override("panel", TUI.new_box(Color(UiTokens.TEXT, 0.05), Color(UiTokens.TEXT, 0.0), 0, margin))


## Rahmen einer zusammenhaengenden Eingabegruppe (z. B. Minus | Zahl | Plus): ein gemeinsamer Rand 0,35, Hoehe H_NORMAL.
static func style_group_frame(frame: PanelContainer) -> void:
	frame.add_theme_stylebox_override("panel", TUI.new_box(Color(UiTokens.TEXT, 0.06), Color(UiTokens.TERMINAL_TEXT, 0.35), 1, Vector4.ZERO))
	frame.custom_minimum_size.y = UiTokens.H_NORMAL


## Knopf ohne eigenen Rand (liegt in einer Gruppe mit gemeinsamem Rand): nur beim Ueberfahren und Druecken eine Flaeche.
static func style_button_flat(button: Button) -> void:
	var clear := Color(UiTokens.TEXT, 0.0)
	var margin := Vector4(UiTokens.SPACE_4, UiTokens.SPACE_4, UiTokens.SPACE_4, UiTokens.SPACE_4)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", TUI.new_box(clear, clear, 0, margin))
	button.add_theme_stylebox_override("hover", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.12), clear, 0, margin))
	button.add_theme_stylebox_override("pressed", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.2), clear, 0, margin))
	button.add_theme_stylebox_override("hover_pressed", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.2), clear, 0, margin))
	button.add_theme_stylebox_override("disabled", TUI.new_box(clear, clear, 0, margin))
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, UiTokens.TERMINAL_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(UiTokens.TERMINAL_TEXT, 0.55))


## Eingabefeld und Auswahl: wie ein Knopf (anklickbar = Rand). flat = ohne eigenen Rand (Teil einer Gruppe, style_group_frame).
static func style_field(control: Control, flat: bool = false) -> void:
	var margin := Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4)
	if control is OptionButton:
		var option := control as OptionButton
		style_button(option)
		# Auswahlfeld: Flaeche Color(TERMINAL_TEXT, 0,06) und Pfeil rechts; Rand wie ein Knopf.
		var field_margin := Vector4(UiTokens.SPACE_12, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)
		option.add_theme_stylebox_override("normal", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.06), Color(UiTokens.TERMINAL_TEXT, 0.35), 1, field_margin))
		option.add_theme_stylebox_override("hover", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.12), Color(UiTokens.TERMINAL_TEXT, 0.7), 1, field_margin))
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.custom_minimum_size.y = UiTokens.H_NORMAL
		option.add_theme_constant_override("arrow_margin", UiTokens.SPACE_12)
		# Eigener Pfeil nach unten (Zeichen aus ui_icons), in der Farbe der Schrift.
		var arrow: Texture2D = load("res://Assets/curated/ui_icons/pfeil_unten.svg") as Texture2D
		if arrow != null:
			option.add_theme_icon_override("arrow", arrow)
			option.add_theme_constant_override("modulate_arrow", 1)
		var popup: PopupMenu = option.get_popup()
		popup.add_theme_stylebox_override("panel", TUI.new_box(UiTokens.TERMINAL_BG, Color(UiTokens.TERMINAL_TEXT, 0.35), 1, Vector4(4, 4, 4, 4)))
		popup.add_theme_stylebox_override("hover", TUI.new_box(Color(UiTokens.TEXT, 0.12), Color(UiTokens.TERMINAL_TEXT, 0.0), 0, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4)))
		for color_name: String in ["font_color", "font_hover_color", "font_focus_color", "font_accelerator_color"]:
			popup.add_theme_color_override(color_name, UiTokens.TERMINAL_TEXT)
		popup.add_theme_font_size_override("font_size", UiTokens.FONT_16)
		return
	var edit: LineEdit = control as LineEdit
	if edit == null:
		return
	if flat:
		var none := Color(UiTokens.TEXT, 0.0)
		edit.add_theme_stylebox_override("normal", TUI.new_box(none, none, 0, margin))
		edit.add_theme_stylebox_override("focus", TUI.new_box(Color(UiTokens.TERMINAL_TEXT, 0.08), none, 0, margin))
		edit.add_theme_stylebox_override("read_only", TUI.new_box(none, none, 0, margin))
	else:
		edit.add_theme_stylebox_override("normal", TUI.new_box(Color(UiTokens.TEXT, 0.06), Color(UiTokens.TERMINAL_TEXT, 0.35), 1, margin))
		edit.add_theme_stylebox_override("focus", TUI.new_box(Color(UiTokens.TEXT, 0.10), Color(UiTokens.TERMINAL_TEXT, 0.7), 1, margin))
		edit.add_theme_stylebox_override("read_only", TUI.new_box(Color(UiTokens.TEXT, 0.03), Color(UiTokens.TERMINAL_TEXT, 0.2), 1, margin))
	edit.add_theme_font_override("font", UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	edit.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	edit.add_theme_color_override("font_color", UiTokens.TERMINAL_TEXT)
	edit.add_theme_color_override("caret_color", UiTokens.TERMINAL_TEXT)

class_name UiTerminalPanel
extends PanelContainer
## Terminal-Baustein (Paket O12): ein einheitlicher Rahmen fuer Frachtaufzug, Haendler, Werkstatt und Tanken.
## Leitidee: Bildschirm im Spiel, TERMINAL_TEXT auf TERMINAL_BG. Farben nur fuers Terminal; Amber nur fuer den einen Hauptknopf.
##
## Aufbau (von oben): Kopf (Name des Geraets, Unterzeile, Status rechts, Schliessen) - Inhaltsbereich (scrollt, Abschnitte mit
## section_label) - Fusszeile mit den Aktionen (nur sichtbar, wenn mindestens eine Aktion sichtbar ist; refresh_footer()).
## Keine Linie an Nicht-Anklickbarem: Abschnitte trennt Abstand, Karten ein heller Grund (style_card).
##
## Benutzung:   var terminal := UiTerminalPanel.new(); add_child(terminal)
##              terminal.set_device_name("Frachtaufzug · Landepad 1"); terminal.content().add_child(...); terminal.footer().add_child(...)
## Eingebettet (Standard): das Fenster des Rahmens (UiShellDrawer) liefert Titel, Schliessen und Esc; der Baustein zeigt nur Kopfzeile ohne
## Schliessen-Knopf. set_standalone(true): eigenes Schliessen ("Schliessen", Signal close_requested), Esc schliesst, Oeffnen/Schliessen ueber UiMotion.

signal close_requested

const TUI: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const SCROLL_MIN: Vector2 = Vector2(270, 240)
const CLOSE_NAME: String = "TerminalClose"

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
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_OFF
	_subtitle.clip_text = true
	names.add_child(_subtitle)
	_status_slot = HBoxContainer.new()
	_status_slot.name = "TerminalStatus"
	_status_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status_slot)
	_close_button = Button.new()
	_close_button.name = CLOSE_NAME
	_close_button.text = "Schließen"
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_button(_close_button)
	_close_button.custom_minimum_size.y = UiTokens.H_COMPACT
	_close_button.visible = false
	_close_button.pressed.connect(_on_close_pressed)
	head.add_child(_close_button)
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
	_scroll.add_child(_content)
	_footer = HBoxContainer.new()
	_footer.name = "TerminalFooter"
	_footer.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_footer.visible = false
	column.add_child(_footer)
	visibility_changed.connect(_on_visibility_changed)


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
	label.add_theme_color_override("font_color", Color(UiTokens.TERMINAL_TEXT, 0.7) if muted else UiTokens.TERMINAL_TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Abschnittsueberschrift im Inhaltsbereich: Barlow Condensed, FONT_20, volle Schrift, ohne Rand (ein Knopf hat Rand, sie nicht).
static func section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	style_label(label, UiTokens.FONT_20, false, true)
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


## Zwei kleine Pfeile (hoch, runter) fuer das Zahlenfeld, in TERMINAL_TEXT gezeichnet (statt der Standardpfeile).
static var _updown_icon: ImageTexture = null

static func updown_icon() -> ImageTexture:
	if _updown_icon != null:
		return _updown_icon
	var image := Image.create(12, 18, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var ink: Color = UiTokens.TERMINAL_TEXT
	for step in 4:
		# Oben: Spitze nach oben, y waechst nach unten; unten: Spitze nach unten.
		for x in range(5 - step, 7 + step):
			image.set_pixel(x, 1 + step, ink)
			image.set_pixel(x, 16 - step, ink)
	_updown_icon = ImageTexture.create_from_image(image)
	return _updown_icon


## Knopf im Terminal. Normal: heller Terminalgrund mit Rand; primary = der eine amberfarbene Hauptknopf (Schrift INK).
## Ueberfahren heller, gedrueckt dunkler mit 3 px oberem Rand, gesperrt gedaempft. Kein Leuchten, kein Verlauf.
static func style_button(button: Button, primary: bool = false) -> void:
	var margin := Vector4(UiTokens.SPACE_12, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)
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
		normal = TUI.new_box(Color(UiTokens.TEXT, 0.06), edge, 1, margin)
		hover = TUI.new_box(Color(UiTokens.TEXT, 0.12), Color(UiTokens.TERMINAL_TEXT, 0.7), 1, margin)
		pressed = TUI.new_box(UiTokens.TERMINAL_BG, Color(UiTokens.TERMINAL_TEXT, 0.7), 1, margin)
	pressed.border_width_top = 3
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", TUI.new_box(Color(UiTokens.TEXT, 0.03), Color(UiTokens.TERMINAL_TEXT, 0.2), 1, margin))
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	var ink: Color = UiTokens.INK if primary else UiTokens.TERMINAL_TEXT
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, ink)
	button.add_theme_color_override("font_disabled_color", Color(UiTokens.TERMINAL_TEXT, 0.55))
	button.custom_minimum_size.y = UiTokens.H_PRIMARY if primary else UiTokens.H_NORMAL


## Karte im Terminal: nur Grund (neutral, nicht gruen), kein Rand. selected = amberfarbener Rand (Auswahl).
static func style_card(card: PanelContainer, selected: bool = false) -> void:
	var margin := Vector4(UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12)
	if selected:
		card.add_theme_stylebox_override("panel", TUI.new_box(Color(UiTokens.TEXT, 0.06), UiTokens.AMBER, 2, margin))
	else:
		card.add_theme_stylebox_override("panel", TUI.new_box(Color(UiTokens.TEXT, 0.05), Color(UiTokens.TEXT, 0.0), 0, margin))


## Eingabefeld und Auswahl: wie ein Knopf (anklickbar = Rand).
static func style_field(control: Control) -> void:
	var margin := Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4)
	if control is OptionButton:
		var option := control as OptionButton
		style_button(option)
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	edit.add_theme_stylebox_override("normal", TUI.new_box(Color(UiTokens.TEXT, 0.06), Color(UiTokens.TERMINAL_TEXT, 0.35), 1, margin))
	edit.add_theme_stylebox_override("focus", TUI.new_box(Color(UiTokens.TEXT, 0.10), Color(UiTokens.TERMINAL_TEXT, 0.7), 1, margin))
	edit.add_theme_stylebox_override("read_only", TUI.new_box(Color(UiTokens.TEXT, 0.03), Color(UiTokens.TERMINAL_TEXT, 0.2), 1, margin))
	edit.add_theme_font_override("font", UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	edit.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	edit.add_theme_color_override("font_color", UiTokens.TERMINAL_TEXT)
	edit.add_theme_color_override("caret_color", UiTokens.TERMINAL_TEXT)

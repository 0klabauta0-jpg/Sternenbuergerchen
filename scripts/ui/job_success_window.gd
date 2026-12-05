extends CanvasLayer
## Paket D3 (30.11.2026): grosses Erfolgsfenster, wenn ein Kampagnen- oder Nebenauftrag als erfuellt gebucht wurde.
## Reine Anzeige: sie zeigt nur, was der Besitzer (SingleplayerRuntimeAdapter) als GEBUCHT meldet, und kennt weder Spielstand noch Buchung.
## Ein Knopf "Weiter" (Amber) schliesst das Fenster; Esc und Eingabe wirken wie "Weiter". Einblenden ueber UiMotion (reduzierte Bewegung: sofort).
##
## Meldung (notice): {title, side, credits:int, blueprints:[String], items:[{label, quantity, pending}], recruits:[String], reputation:[String],
## unlocks:[String]}. Leere Abschnitte erscheinen nicht.
signal continued

const TACTICAL_UI_THEME_SCRIPT: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const CREDIT_TEXT: GDScript = preload("res://scripts/core/credit_text.gd")
const PANEL_WIDTH: float = 520.0

var _root: Control
var _panel: PanelContainer
var _box: VBoxContainer
var _title_label: Label
var _job_label: Label
var _rows_box: VBoxContainer
var _button: Button
var _open: bool = false
var _notice: Dictionary = {}

func _ready() -> void:
	name = "JobSuccessWindow"
	layer = 1050
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = _open

func _build() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "SuccessRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(UiTokens.INK, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.name = "SuccessPanel"
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_panel.add_theme_stylebox_override("panel", TACTICAL_UI_THEME_SCRIPT.new_shadow_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_24, UiTokens.SPACE_24, UiTokens.SPACE_24, UiTokens.SPACE_24), UiTokens.RADIUS, 20, 6, 0.45))
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.name = "SuccessBox"
	_box.add_theme_constant_override("separation", UiTokens.SPACE_12)
	_panel.add_child(_box)
	_title_label = _label("SuccessTitle", "Auftrag erfüllt", UiTokens.FONT_34, UiTokens.GREEN, true)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title_label)
	_job_label = _label("SuccessJob", "", UiTokens.FONT_20, UiTokens.TEXT, false)
	_job_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_job_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_job_label)
	var line := HSeparator.new()
	line.name = "SuccessLine"
	_box.add_child(line)
	_rows_box = VBoxContainer.new()
	_rows_box.name = "SuccessRows"
	_rows_box.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_box.add_child(_rows_box)
	var gap := Control.new()
	gap.name = "ButtonGap"
	gap.custom_minimum_size = Vector2(0.0, UiTokens.SPACE_8)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(gap)
	_button = Button.new()
	_button.name = "WeiterButton"
	_button.text = "Weiter"
	_button.custom_minimum_size = Vector2(200.0, UiTokens.H_PRIMARY)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.focus_mode = Control.FOCUS_ALL
	_button.set_meta("global_button_sfx_force", true)
	TACTICAL_UI_THEME_SCRIPT.style_command_button(_button, "command")
	_button.add_theme_font_override("font", UiTokens.font_heading())
	_button.add_theme_font_size_override("font_size", UiTokens.FONT_20)
	_button.pressed.connect(close)
	_box.add_child(_button)

func _label(label_name: String, text: String, size: int, color: Color, heading: bool) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text
	label.add_theme_font_override("font", UiTokens.font_heading() if heading else UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	label.add_theme_font_size_override("font_size", maxi(size, UiTokens.FONT_14))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Zeigt die Meldung. Ein offenes Fenster wird ersetzt (der Besitzer reiht mehrere Meldungen selbst hintereinander ein).
func show_notice(notice: Dictionary) -> void:
	_build()
	_notice = notice.duplicate(true)
	_job_label.text = String(notice.get("title", ""))
	for child in _rows_box.get_children():
		_rows_box.remove_child(child)
		child.queue_free()
	var credits: int = int(notice.get("credits", 0))
	if credits != 0:
		_add_row("Lohn", ("+" if credits > 0 else "") + CREDIT_TEXT.format(credits, " Credits"), UiTokens.AMBER, true)
	var blueprints: Array = Array(notice.get("blueprints", []))
	if not blueprints.is_empty():
		_add_row("Neuer Bauplan" if blueprints.size() == 1 else "Neue Baupläne", "\n".join(PackedStringArray(blueprints)), UiTokens.TEAL, false)
	var item_lines := PackedStringArray()
	for entry_variant: Variant in Array(notice.get("items", [])):
		var entry: Dictionary = Dictionary(entry_variant)
		var text: String = String(entry.get("label", ""))
		if int(entry.get("quantity", 1)) > 1: text = "%d× %s" % [int(entry.quantity), text]
		if bool(entry.get("pending", false)): text += " (Lager voll, liegt bereit)"
		item_lines.append(text)
	if not item_lines.is_empty():
		_add_row("Erhalten", "\n".join(item_lines), UiTokens.TEXT, false)
	if not Array(notice.get("recruits", [])).is_empty():
		_add_row("Neu dabei", "\n".join(PackedStringArray(Array(notice.recruits))), UiTokens.TEXT, false)
	if not Array(notice.get("reputation", [])).is_empty():
		_add_row("Ruf", "\n".join(PackedStringArray(Array(notice.reputation))), UiTokens.TEXT, false)
	if not Array(notice.get("unlocks", [])).is_empty():
		_add_row("Freigeschaltet", "\n".join(PackedStringArray(Array(notice.unlocks))), UiTokens.GREEN, false)
	_open = true
	_root.visible = true
	UiMotion.fade_in(_root)
	_button.grab_focus.call_deferred()

func _add_row(caption: String, value: String, value_color: Color, large: bool) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + caption
	row.add_theme_constant_override("separation", UiTokens.SPACE_16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := _label("Caption", caption, UiTokens.FONT_16, UiTokens.TEXT_MUTED, false)
	left.custom_minimum_size = Vector2(150.0, 0.0)
	left.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	row.add_child(left)
	var right := _label("Value", value, UiTokens.FONT_26 if large else UiTokens.FONT_20, value_color, large)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(right)
	_rows_box.add_child(row)

func is_open() -> bool:
	return _open

## "Weiter": Fenster zu und Signal; der Besitzer zeigt danach die naechste wartende Meldung.
func close() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	continued.emit()

## Fuer Pruefer und Aufnahme: was gerade zu sehen ist.
func get_snapshot() -> Dictionary:
	var rows: Array = []
	if _rows_box != null:
		for row: Node in _rows_box.get_children():
			if row.is_queued_for_deletion(): continue
			rows.append({"caption": String((row.get_child(0) as Label).text), "value": String((row.get_child(1) as Label).text)})
	return {"open": _open, "visible": _root != null and _root.visible, "title": _title_label.text if _title_label != null else "", "job": _job_label.text if _job_label != null else "", "rows": rows, "button": _button.text if _button != null else "", "button_visible": _button != null and _button.is_visible_in_tree()}

func _input(event: InputEvent) -> void:
	if not _open:
		return
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo and key_event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		var viewport := get_viewport()
		if viewport != null: viewport.set_input_as_handled()
		close()

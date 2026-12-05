## Pausenknopf und Pausenband (Task docs/tasks/MANUELLE_PAUSE_2026_12_01.md). Liest nur den Stand des Autoloads
## WorldPause und sendet request_toggle(); speichert keinen eigenen Pausenzustand.
extends CanvasLayer

const LAYER_INDEX := 120
const CONTEXT_POLL_SECONDS := 0.25
const HINT_SECONDS := 2.5
const TEXT_PAUSE := "Pause (P)"
const TEXT_RESUME := "Fortsetzen (P)"
const TEXT_CLIENT := "Pause nur durch Host"
const PAUSE_AMBER := Color(0.95, 0.78, 0.30)

var _row: HBoxContainer = null
var _button: Button = null
var _banner: PanelContainer = null
var _banner_label: Label = null
var _hint_label: Label = null
var _help_button: Button = null
var _frame: Panel = null
var _context_elapsed: float = CONTEXT_POLL_SECONDS
var _hint_remaining: float = 0.0


func _ready() -> void:
	layer = LAYER_INDEX
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	var pause: Node = get_parent()
	if pause != null and pause.has_signal("pause_state_changed"):
		pause.connect("pause_state_changed", _on_state_changed)
		pause.connect("pause_request_rejected", _on_request_rejected)
	_refresh()


func _process(delta: float) -> void:
	if _hint_remaining > 0.0:
		_hint_remaining -= delta
		if _hint_remaining <= 0.0:
			_hint_label.visible = false
	_context_elapsed += delta
	if _context_elapsed < CONTEXT_POLL_SECONDS:
		return
	_context_elapsed = 0.0
	_refresh()


func get_indicator_snapshot() -> Dictionary:
	return {
		"visible": _row != null and _row.visible,
		"button_text": _button.text if _button != null else "",
		"button_disabled": _button.disabled if _button != null else true,
		"banner_visible": _banner != null and _banner.visible,
		"banner_text": _banner_label.text if _banner_label != null else "",
		"hint_text": _hint_label.text if _hint_label != null and _hint_label.visible else "",
	}


## Knopfdruck ohne Maus (Verifier, Tastatursteuerung der UI).
func press_button() -> void:
	if _button != null and not _button.disabled:
		_on_button_pressed()


func _build() -> void:
	# E7: Rahmen um das ganze Bild, damit die Pause auch beim Blick auf die Karte auffällt. Fängt keine Eingaben ab.
	_frame = Panel.new()
	_frame.name = "WorldPauseFrame"
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := StyleBoxFlat.new()
	frame_style.draw_center = false
	frame_style.border_color = PAUSE_AMBER
	frame_style.set_border_width_all(6)
	_frame.add_theme_stylebox_override("panel", frame_style)
	_frame.visible = false
	add_child(_frame)
	var anchor := Control.new()
	anchor.name = "WorldPauseAnchor"
	anchor.set_anchors_preset(Control.PRESET_TOP_WIDE)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	var column := VBoxContainer.new()
	column.name = "WorldPauseColumn"
	column.set_anchors_preset(Control.PRESET_CENTER_TOP)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.position.y = 4.0
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(column)
	_row = HBoxContainer.new()
	_row.name = "WorldPauseRow"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_row)
	_button = Button.new()
	_button.name = "WorldPauseButton"
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(150, 28)
	_button.add_theme_font_size_override("font_size", 14)
	_button.pressed.connect(_on_button_pressed)
	_row.add_child(_button)
	_help_button = Button.new()
	_help_button.name = "WorldPauseControlsHelpButton"
	_help_button.text = "Steuerung (F1)"
	_help_button.tooltip_text = "Zeigt die Seite Kartensteuerung."
	_help_button.focus_mode = Control.FOCUS_NONE
	_help_button.custom_minimum_size = Vector2(130, 28)
	_help_button.add_theme_font_size_override("font_size", 14)
	_help_button.pressed.connect(_on_help_pressed)
	_row.add_child(_help_button)
	_banner = PanelContainer.new()
	_banner.name = "WorldPauseBanner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.10, 0.88)
	style.border_color = PAUSE_AMBER
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 40
	style.content_margin_right = 40
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_banner.add_theme_stylebox_override("panel", style)
	_banner_label = Label.new()
	_banner_label.name = "WorldPauseBannerLabel"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 34)
	_banner_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45))
	var banner_column := VBoxContainer.new()
	banner_column.add_child(_banner_label)
	var banner_note := Label.new()
	banner_note.name = "WorldPauseBannerNote"
	banner_note.text = "Die Welt steht. Planen bleibt möglich."
	banner_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_note.add_theme_font_size_override("font_size", 16)
	banner_column.add_child(banner_note)
	_banner.add_child(banner_column)
	_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_banner)
	_hint_label = Label.new()
	_hint_label.name = "WorldPauseHint"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.95, 0.70, 0.55))
	_hint_label.visible = false
	column.add_child(_hint_label)


func _refresh() -> void:
	var pause: Node = get_parent()
	if pause == null or not pause.has_method("get_state") or _row == null:
		return
	var state: Dictionary = pause.call("get_state")
	var paused: bool = bool(state.get("paused", false))
	# Im Spiel immer sichtbar; ausserhalb einer Spielwelt nur, solange noch eine Pause angezeigt werden muss.
	_row.visible = bool(state.get("has_world_context", false)) or paused
	var can_toggle: bool = bool(state.get("can_toggle", true))
	_button.disabled = not can_toggle
	_button.text = TEXT_CLIENT if not can_toggle else (TEXT_RESUME if paused else TEXT_PAUSE)
	_button.tooltip_text = "Im Mehrspieler kann nur der Host die Welt anhalten." if not can_toggle else "Hält die ganze Welt an. Planen und Menüs bleiben bedienbar."
	_banner.visible = paused
	_frame.visible = paused
	var by_name: String = String(state.get("paused_by_name", "")).strip_edges()
	_banner_label.text = "PAUSE · pausiert von %s" % by_name if bool(state.get("is_network_client", false)) or (not by_name.is_empty() and by_name != "Du") else "PAUSE"


func _on_button_pressed() -> void:
	var pause: Node = get_parent()
	if pause != null and pause.has_method("request_toggle"):
		pause.call("request_toggle", "button")


func _on_help_pressed() -> void:
	var menu: Node = get_node_or_null("/root/GlobalEscapeMenu")
	if menu != null:
		menu.call("open_controls", true)


func _on_state_changed(_state: Dictionary) -> void:
	_refresh()


func _on_request_rejected(reason: String) -> void:
	var text := ""
	match reason:
		"host_only": text = "Nur der Host kann pausieren."
		"system_hold": text = "Gerade nicht möglich."
		_: return
	_hint_label.text = text
	_hint_label.visible = true
	_hint_remaining = HINT_SECONDS
	_refresh()

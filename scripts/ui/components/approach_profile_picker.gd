extends VBoxContainer
## Kleine Zeichenknoepfe fuer Anflugart (Tiefflug / Normal / Steil) und Haltung (Vorsichtig / Normal / Aggressiv)
## auf der Schiffskarte, neben der Wahlscheibe der Anflugrichtung (Task ANFLUG_HALTUNG_FLIEGERKARTE_2026_12_06).
## Nur Darstellung: der Knopf meldet die Wahl per Signal, der Controller sendet denselben Befehl wie das Detailfenster
## (set_dropship_approach_path / set_dropship_approach_style). Die aktive Wahl kommt bei jedem Auffrischen von der Karte.
## Hoehe passt in die Zeile der Wahlscheibe (56), damit die Schiffskarte gleich gross bleibt.
## Zeichen: die Strichzeichen des gemeinsamen Satzes (UiShellIcons anflug_* / haltung_*, weisse SVGs, Farbe ueber die
## Icon-Farben des Knopfes). Fehlt eine Datei, zeichnet der Knopf sein eigenes Ersatzzeichen.

signal path_selected(path: String)
signal style_selected(style: String)

const AIR_DEFENSE_PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
## Reihenfolge auf der Karte: von flach nach steil, von vorsichtig nach aggressiv.
const PATH_ORDER: Array[String] = ["tief", "normal", "steil"]
const STYLE_ORDER: Array[String] = ["vorsichtig", "normal", "aggressiv"]
const PATH_NAMES := {"tief": "Tiefflug", "normal": "Normal", "steil": "Steil"}
const STYLE_NAMES := {"vorsichtig": "Vorsichtig (defensiv)", "normal": "Normal", "aggressiv": "Aggressiv"}
## Knopf -> Kennung im gemeinsamen Zeichensatz (gleiche Haltungszeichen wie die Haltungsreihe der Befehlsleiste).
const ICON_IDS := {
	"path_tief": "anflug_tief", "path_normal": "anflug_normal", "path_steil": "anflug_steil",
	"style_vorsichtig": "haltung_vorsichtig", "style_normal": "haltung_normal", "style_aggressiv": "haltung_aggressiv",
}
const BUTTON_SIZE := Vector2(30, 26)
## Zeichengroesse im Knopf (die SVGs sind 24x24; 20 laesst im 26 hohen Knopf Luft zum Rand).
const ICON_SIZE := 20
const ROW_GAP := 4

var _path_buttons: Dictionary = {}
var _style_buttons: Dictionary = {}


## Knopf mit Strichzeichen aus UiShellIcons; ohne Datei ein selbst gezeichnetes Ersatzzeichen (24er Raster, Strich 1,6).
class GlyphButton extends Button:
	var glyph: String = ""

	func _draw() -> void:
		if icon != null:
			return
		var color: Color = UiTokens.TEXT_DISABLED if disabled else (UiTokens.INK if button_pressed else UiTokens.TEXT)
		var s: float = minf(size.x, size.y) / 24.0 * 0.82
		var o: Vector2 = size * 0.5 - Vector2(12, 12) * s
		var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
		var w: float = 1.6
		match glyph:
			"path_tief", "path_normal", "path_steil":
				draw_line(p.call(2, 21), p.call(22, 21), color, w, true)
				var start: Vector2 = {"path_tief": Vector2(2, 15), "path_normal": Vector2(3, 5), "path_steil": Vector2(13, 2)}[glyph]
				var touch := Vector2(17, 18) if glyph != "path_steil" else Vector2(15, 18)
				draw_line(p.call(start.x, start.y), p.call(touch.x, touch.y), color, w, true)
				var dir: Vector2 = (touch - start).normalized()
				var side := Vector2(-dir.y, dir.x)
				draw_line(p.call(touch.x, touch.y), p.call(touch.x - dir.x * 5 + side.x * 3, touch.y - dir.y * 5 + side.y * 3), color, w, true)
				draw_line(p.call(touch.x, touch.y), p.call(touch.x - dir.x * 5 - side.x * 3, touch.y - dir.y * 5 - side.y * 3), color, w, true)
			"style_vorsichtig":
				draw_polyline(PackedVector2Array([p.call(12, 2), p.call(20, 5), p.call(19, 13), p.call(12, 21), p.call(5, 13), p.call(4, 5), p.call(12, 2)]), color, w, true)
			"style_normal":
				draw_arc(p.call(12, 12), 8.0 * s, 0.0, TAU, 24, color, w, true)
				draw_circle(p.call(12, 12), 2.2 * s, color)
			"style_aggressiv":
				draw_polyline(PackedVector2Array([p.call(4, 6), p.call(11, 12), p.call(4, 18)]), color, w, true)
				draw_polyline(PackedVector2Array([p.call(12, 6), p.call(19, 12), p.call(12, 18)]), color, w, true)


func _init() -> void:
	name = "ApproachProfilePicker"
	add_theme_constant_override("separation", ROW_GAP)
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_row("PathRow", PATH_ORDER, _path_buttons, "path")
	_build_row("StyleRow", STYLE_ORDER, _style_buttons, "style")


func _build_row(row_name: String, ids: Array[String], store: Dictionary, kind: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(row)
	for id in ids:
		var button := GlyphButton.new()
		button.name = "%s_%s" % [kind, id]
		button.glyph = "%s_%s" % [kind, id]
		button.icon = UiShellIcons.get_icon(ICON_IDS[button.glyph])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		button.set_meta("approach_profile_icon_id", ICON_IDS[button.glyph])
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = BUTTON_SIZE
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.set_meta("mission_dropship_card_command_button", true)
		button.set_meta("mission_dropship_card_command", "%s_%s" % [kind, id])
		button.set_meta("approach_profile_kind", kind)
		button.set_meta("approach_profile_id", id)
		_style_button(button)
		row.add_child(button)
		store[id] = button
		if kind == "path":
			button.pressed.connect(func() -> void: path_selected.emit(id))
		else:
			button.pressed.connect(func() -> void: style_selected.emit(id))


## Ruhezustand wie die Kartenknoepfe (SURFACE_2, Rand LINE); gewaehlt: Fuellung AMBER, Zeichen INK (deutlich aktiv).
func _style_button(button: Button) -> void:
	var margin := Vector4.ZERO
	var tactical_theme = preload("res://scripts/ui/tactical_ui_theme.gd")
	button.add_theme_stylebox_override("normal", tactical_theme.build_flat_stylebox(UiTokens.SURFACE_2, UiTokens.LINE, 4, 1, margin))
	button.add_theme_stylebox_override("hover", tactical_theme.build_flat_stylebox(UiTokens.SURFACE_3, UiTokens.AMBER, 4, 1, margin))
	button.add_theme_stylebox_override("pressed", tactical_theme.build_flat_stylebox(UiTokens.AMBER, UiTokens.AMBER, 4, 1, margin))
	button.add_theme_stylebox_override("hover_pressed", tactical_theme.build_flat_stylebox(UiTokens.AMBER.lightened(0.1), UiTokens.AMBER, 4, 1, margin))
	button.add_theme_stylebox_override("disabled", tactical_theme.build_flat_stylebox(UiTokens.SURFACE_1, UiTokens.LINE, 4, 1, margin))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Zeichenfarbe wie beim Ersatzzeichen: TEXT in Ruhe, INK auf AMBER (gewaehlt), TEXT_DISABLED gesperrt.
	button.add_theme_constant_override("icon_max_width", ICON_SIZE)
	button.add_theme_color_override("icon_normal_color", UiTokens.TEXT)
	button.add_theme_color_override("icon_hover_color", UiTokens.TEXT)
	button.add_theme_color_override("icon_focus_color", UiTokens.TEXT)
	button.add_theme_color_override("icon_pressed_color", UiTokens.INK)
	button.add_theme_color_override("icon_hover_pressed_color", UiTokens.INK)
	button.add_theme_color_override("icon_disabled_color", UiTokens.TEXT_DISABLED)


## Aktive Wahl und Hinweise setzen (vom Presenter bei jedem Auffrischen, aus der Karte gelesen).
func set_state(active_path: String, active_style: String, disabled: bool, pilot_skill: float = -1.0) -> void:
	var path: String = AIR_DEFENSE_PLAN.sanitize_path(active_path)
	var style: String = AIR_DEFENSE_PLAN.sanitize_style(active_style)
	for id in _path_buttons:
		var button: Button = _path_buttons[id]
		button.set_pressed_no_signal(id == path)
		button.disabled = disabled
		button.tooltip_text = "Anflug: %s%s\n%s" % [PATH_NAMES[id], " (gewählt)" if id == path else "", AIR_DEFENSE_PLAN.path_tooltip(id, pilot_skill)]
		button.queue_redraw()
	for id in _style_buttons:
		var button: Button = _style_buttons[id]
		button.set_pressed_no_signal(id == style)
		button.disabled = disabled
		button.tooltip_text = "Haltung: %s%s\n%s" % [STYLE_NAMES[id], " (gewählt)" if id == style else "", String(AIR_DEFENSE_PLAN.STYLE_TOOLTIPS.get(id, ""))]
		button.queue_redraw()


func get_active_path() -> String:
	for id in _path_buttons:
		if (_path_buttons[id] as Button).button_pressed:
			return id
	return ""


func get_active_style() -> String:
	for id in _style_buttons:
		if (_style_buttons[id] as Button).button_pressed:
			return id
	return ""

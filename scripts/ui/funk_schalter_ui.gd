class_name FunkSchalterUi
extends RefCounted
## Funk Paket 5: Knopf an der Fireteam-Karte (An, Minimiert, Aus je Trupp) und das kleine Symbol für „Minimiert".
## Nur Aussehen und Beschriftung. Welche Stufe gilt und was angezeigt wird, entscheidet der Einsatz-Controller.

const SETTINGS_SCRIPT: GDScript = preload("res://scripts/ui/comic_bubble_settings.gd")

const SWITCH_NAME: String = "A5FunkSwitch"
const ICON_NAME: String = "A5FunkIcon"
## Der Knopf ist genau so groß wie sein sichtbarer Kasten: keine versteckte Klickfläche darüber hinaus.
const SWITCH_SIZE: Vector2 = Vector2(54.0, 24.0)
const ICON_SIZE: Vector2 = Vector2(18.0, 18.0)


static func switch_text(level: String) -> String:
	match SETTINGS_SCRIPT.call("normalize_funk_level", level):
		SETTINGS_SCRIPT.FUNK_MINIMIERT:
			return "Funk mini"
		SETTINGS_SCRIPT.FUNK_AUS:
			return "Funk aus"
		_:
			return "Funk an"


static func switch_tooltip(level: String) -> String:
	var current: String = String(SETTINGS_SCRIPT.call("funk_level_label", level))
	var following: String = String(SETTINGS_SCRIPT.call("funk_level_label", String(SETTINGS_SCRIPT.call("next_funk_level", level))))
	return "Funk dieses Trupps: %s\nTruppführer-Funk und Sätze der Mitglieder.\nKlick schaltet auf: %s\n(Gilt nur für diesen Einsatz.)" % [current, following]


static func build_switch() -> Button:
	var button := Button.new()
	button.name = SWITCH_NAME
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.clip_text = true
	button.custom_minimum_size = SWITCH_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.set_meta("ui_sets_gameplay_truth", false)
	apply_switch(button, SETTINGS_SCRIPT.FUNK_AN, 11)
	return button


static func apply_switch(button: Button, level: String, font_size: int) -> void:
	if button == null:
		return
	var normalized: String = String(SETTINGS_SCRIPT.call("normalize_funk_level", level))
	var style_key: String = "%s|%d" % [normalized, font_size]
	if String(button.get_meta("funk_style_key", "")) == style_key:
		return
	button.set_meta("funk_style_key", style_key)
	var text: String = switch_text(normalized)
	if button.text != text:
		button.text = text
	button.tooltip_text = switch_tooltip(normalized)
	button.set_meta("funk_level", normalized)
	button.add_theme_font_size_override("font_size", font_size)
	var border: Color = Color(0.45, 0.78, 0.55, 1.0)
	var fill: Color = Color(0.07, 0.15, 0.11, 0.96)
	if normalized == SETTINGS_SCRIPT.FUNK_MINIMIERT:
		border = Color(0.95, 0.76, 0.32, 1.0)
		fill = Color(0.18, 0.14, 0.05, 0.96)
	elif normalized == SETTINGS_SCRIPT.FUNK_AUS:
		border = Color(0.55, 0.58, 0.62, 1.0)
		fill = Color(0.10, 0.11, 0.12, 0.96)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = fill.lightened(0.12) if state == "hover" else fill
		box.border_color = border
		box.set_border_width_all(1)
		box.set_corner_radius_all(3)
		box.content_margin_left = 3.0
		box.content_margin_right = 3.0
		box.content_margin_top = 1.0
		box.content_margin_bottom = 1.0
		button.add_theme_stylebox_override(state, box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, Color(0.94, 0.96, 0.94, 1.0))


static func build_icon() -> Label:
	var icon := Label.new()
	icon.name = ICON_NAME
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	icon.custom_minimum_size = ICON_SIZE
	icon.size = ICON_SIZE
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.clip_text = true
	icon.z_index = 22
	icon.tooltip_text = "Funkspruch. Darüberfahren oder anklicken zeigt den Satz."
	icon.visible = false
	return icon


## Ausrufezeichen für wichtige Meldungen, kleine Sprechblase (drei Punkte) für neue. `gelesen`: der Satz wurde schon gezeigt.
static func apply_icon(icon: Label, wichtig: bool, gelesen: bool) -> void:
	if icon == null:
		return
	var text: String = "!" if wichtig else "…"
	if icon.text != text:
		icon.text = text
	var key: String = "%s|%s" % [str(wichtig), str(gelesen)]
	if String(icon.get_meta("funk_icon_key", "")) != key:
		icon.set_meta("funk_icon_key", key)
		var box := StyleBoxFlat.new()
		if wichtig:
			box.bg_color = Color(0.86, 0.30, 0.18, 0.96)
			box.border_color = Color(1.0, 0.86, 0.72, 1.0)
			icon.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
		else:
			box.bg_color = Color(0.93, 0.95, 0.94, 0.96)
			box.border_color = Color(0.55, 0.80, 0.70, 1.0)
			icon.add_theme_color_override("font_color", Color(0.08, 0.12, 0.12, 1.0))
		box.set_border_width_all(1)
		box.set_corner_radius_all(8)
		box.content_margin_left = 0.0
		box.content_margin_right = 0.0
		box.content_margin_top = 0.0
		box.content_margin_bottom = 0.0
		icon.add_theme_stylebox_override("normal", box)
		icon.add_theme_font_size_override("font_size", 12)
		icon.modulate = Color(1.0, 1.0, 1.0, 0.62 if gelesen else 1.0)

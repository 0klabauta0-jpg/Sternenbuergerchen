class_name UiShellStyle
extends RefCounted
## Gemeinsame Stilhelfer der vier Rahmen-Bausteine (Paket O5a). Nur Werte aus UiTokens, Flächen über TacticalUITheme.new_box.
## Überfahren = SURFACE_3 mit Rand TEXT_DISABLED, gedrückt = INK mit Rand LINE und 3 px oberem Rand, kein Amber, kein Glühen.

const TUI: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")


static func label(text: String, font_size: int, color: Color, heading: bool = false) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD) if heading else UiTokens.font_body(UiTokens.WEIGHT_REGULAR))
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


static func box(fill: Color, border: Color, border_width: int = 1, margin: Vector4 = Vector4.ZERO, radius: int = UiTokens.RADIUS) -> StyleBoxFlat:
	return TUI.new_box(fill, border, border_width, margin, radius)


## Fläche mit Schatten (Entwurf E1). Tafeln: tile_box. Schwebendes Gerät: shadow_box(..., 20, 6, 0.45).
static func shadow_box(fill: Color, border: Color, border_width: int, margin: Vector4, radius: int, shadow_size: int, offset_y: int, alpha: float) -> StyleBoxFlat:
	return TUI.new_shadow_box(fill, border, border_width, margin, radius, shadow_size, offset_y, alpha)


## Tafel der rechten Spalte, Leute-Karte: Ecke 4, Schatten 0/2/8, Schwarz 35 %.
static func tile_box(fill: Color, border: Color, border_width: int = 1, margin: Vector4 = Vector4.ZERO) -> StyleBoxFlat:
	return shadow_box(fill, border, border_width, margin, UiTokens.RADIUS, 8, 2, 0.35)


## Kleiner Hilfs-Knopf mit einem Strichzeichen (Größe size, Zeichen icon_size), Stil wie style_button.
static func icon_button(icon_id: String, size: Vector2, icon_size: int, color: Color, fill: Color = UiTokens.SURFACE_1, border: Color = UiTokens.LINE) -> Button:
	var button := Button.new()
	button.custom_minimum_size = size
	style_button(button, fill, border, Vector4.ZERO)
	button.icon = ICONS.get_icon(icon_id)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", icon_size)
	for color_name: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, color)
	return button


## Knopf im Sicht-Stil der Musterseite. fill/border = Ruhezustand; Überfahren und Gedrückt nach den O2-Regeln.
static func style_button(button: Button, fill: Color = UiTokens.SURFACE_2, border: Color = UiTokens.LINE, margin: Vector4 = Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4)) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", box(fill, border, 1, margin))
	button.add_theme_stylebox_override("hover", box(UiTokens.SURFACE_3, UiTokens.TEXT_DISABLED, 1, margin))
	var pressed := box(UiTokens.INK, UiTokens.LINE, 1, margin)
	pressed.border_width_top = 3
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", box(UiTokens.SURFACE_1, UiTokens.LINE, 1, margin))
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, UiTokens.TEXT)
	button.add_theme_color_override("font_disabled_color", UiTokens.TEXT_DISABLED)
	button.add_theme_constant_override("icon_max_width", 24)


## Gibt den Kindern des Knotens sofort den Abschied (aus dem Baum genommen, dann zur Freigabe vorgemerkt).
static func clear_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

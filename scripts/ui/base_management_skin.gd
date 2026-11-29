extends RefCounted
## Visual vocabulary derived from management_concept_01; no gameplay state.
## Seit Paket O1 (29.11.2026): Farben und Schriften nur aus UiTokens.
## Alt -> Aufgabe: INK 09232e -> SURFACE_1 (Fenster) | CARD 133640 -> SURFACE_2 | EDGE 3c626b -> LINE | CREAM -> TEXT
## MUTED aac0c2 -> TEXT_MUTED | AMBER efc376 -> AMBER | CYAN 67c9c5 -> TEAL
const INK: Color = UiTokens.SURFACE_1
const CARD: Color = UiTokens.SURFACE_2
const EDGE: Color = UiTokens.LINE
const CREAM: Color = UiTokens.TEXT
const MUTED: Color = UiTokens.TEXT_MUTED
const AMBER: Color = UiTokens.AMBER
const CYAN: Color = UiTokens.TEAL
const TEXT_ON_AMBER: Color = UiTokens.INK

static func box(color:Color=INK,inset:int=18)->StyleBoxFlat:
	var style:=StyleBoxFlat.new();style.bg_color=color;style.border_color=EDGE
	style.set_border_width_all(1);style.set_corner_radius_all(7);style.set_content_margin_all(inset)
	return style

static func panel(control:Control,inset:bool=false)->void:
	control.add_theme_stylebox_override("panel",box(CARD if inset else INK,14 if inset else 22))

static func label(control:Label,font_size:int=16,muted:bool=false)->void:
	control.add_theme_color_override("font_color",MUTED if muted else CREAM)
	control.add_theme_font_override("font",UiTokens.font_body(UiTokens.WEIGHT_REGULAR))
	control.add_theme_font_size_override("font_size",font_size)
	control.add_theme_constant_override("line_spacing",4)
	control.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

static func eyebrow(control:Label)->void:
	label(control,14);control.add_theme_color_override("font_color",AMBER)

static func button(control:Button,primary:bool=false)->void:
	var normal:=box(AMBER if primary else CARD,10)
	normal.border_color=AMBER if primary else EDGE
	control.add_theme_stylebox_override("normal",normal)
	var hover:=normal.duplicate();hover.bg_color=AMBER.lightened(0.2) if primary else UiTokens.SURFACE_3;hover.border_color=AMBER
	control.add_theme_stylebox_override("hover",hover)
	var pressed:=normal.duplicate();pressed.bg_color=AMBER.darkened(0.12) if primary else UiTokens.SURFACE_1
	control.add_theme_stylebox_override("pressed",pressed)
	control.add_theme_stylebox_override("disabled",box(UiTokens.SURFACE_1,10))
	control.add_theme_color_override("font_color",TEXT_ON_AMBER if primary else CREAM)
	control.add_theme_color_override("font_hover_color",TEXT_ON_AMBER if primary else CREAM)
	control.add_theme_color_override("font_pressed_color",TEXT_ON_AMBER if primary else CREAM)
	control.add_theme_color_override("font_disabled_color",UiTokens.TEXT_DISABLED)
	control.add_theme_font_override("font",UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	control.add_theme_font_size_override("font_size",16)
	control.custom_minimum_size.y=42

static func rule(host:Control)->void:
	var separator:=HSeparator.new();separator.add_theme_color_override("separator",EDGE);host.add_child(separator)

class_name TacticalUITheme
extends RefCounted
## Gemeinsames Godot-Theme der Oberfläche. Seit Paket O1 (29.11.2026) kommen alle Farben und Schriften aus UiTokens.
## Die COLOR_*-Namen bleiben als Aliase, damit alle Aufrufer weiter kompilieren.

# Alt -> Aufgabe: PANEL 071f29 -> SURFACE_1 | PANEL_ALT 102f3b -> SURFACE_2 | PANEL_SELECTED 092630 -> INK (vertiefte Fläche)
# BORDER 2e7b8a -> LINE | BORDER_SELECTED ffd348 -> AMBER | TEXT f4f2e9 -> TEXT | TEXT_MUTED a8c0ca -> TEXT_MUTED
# TEXT_DARK 07202a -> INK | ACCENT 29e1e7 -> TEAL (Auskunft; Handeln und Fokus nehmen AMBER) | SUCCESS 37d9bf -> GREEN
# WARNING ffd348 -> AMBER | DANGER f47572 -> RED | NEUTRAL 8caab8 -> TEXT_MUTED
const COLOR_PANEL: Color = UiTokens.SURFACE_1
const COLOR_PANEL_ALT: Color = UiTokens.SURFACE_2
const COLOR_PANEL_SELECTED: Color = UiTokens.INK
const COLOR_BORDER: Color = UiTokens.LINE
const COLOR_BORDER_SELECTED: Color = UiTokens.AMBER
const COLOR_TEXT: Color = UiTokens.TEXT
const COLOR_TEXT_MUTED: Color = UiTokens.TEXT_MUTED
const COLOR_TEXT_DISABLED: Color = UiTokens.TEXT_DISABLED
const COLOR_TEXT_DARK: Color = UiTokens.INK
const COLOR_ACCENT: Color = UiTokens.TEAL
const COLOR_ACTION: Color = UiTokens.AMBER
const COLOR_HOVER: Color = UiTokens.SURFACE_3
const COLOR_SUCCESS: Color = UiTokens.GREEN
const COLOR_WARNING: Color = UiTokens.AMBER
const COLOR_DANGER: Color = UiTokens.RED
const COLOR_NEUTRAL: Color = UiTokens.TEXT_MUTED
const HEADING_FONT_PATH: String = "res://Assets/curated/ui_fonts/BarlowCondensed-SemiBold.ttf"
const REFERENCE_PANEL_FRAME_SCRIPT: GDScript = preload("res://scripts/ui/reference_panel_frame.gd")

const CORNER_RADIUS := 6
const SPACING := 8
const FONT_SIZE := 14
const BUTTON_FONT_SIZE := 13
const ACTION_TILE_SIZE := Vector2(52.0, 52.0)
const COMPACT_ICON_SIZE := Vector2(18.0, 18.0)
const TOOL_ICON_SIZE := Vector2(24.0, 24.0)
const CARD_PADDING := Vector4(8.0, 6.0, 8.0, 6.0)
const BADGE_PADDING := Vector4(7.0, 3.0, 7.0, 3.0)
const COLOR_BUTTON_LIGHT: Color = UiTokens.TEXT_MUTED
const COLOR_BUTTON_BORDER: Color = UiTokens.LINE
const COLOR_FEEDBACK_BUBBLE_TEXT: Color = UiTokens.INK
const COLOR_FEEDBACK_BUBBLE_OUTLINE: Color = UiTokens.TEXT
const FEEDBACK_BUBBLE_LABEL_FONT_SIZE := 11

static var _flat_stylebox_cache: Dictionary = {}
static var _native_theme: Theme
static var _heading_font: Font


static func get_theme() -> Theme:
	if _native_theme != null:
		return _native_theme
	var result := Theme.new()
	result.default_font = UiTokens.font_body(UiTokens.WEIGHT_REGULAR)
	result.default_font_size = FONT_SIZE
	var panel := build_flat_stylebox(COLOR_PANEL, COLOR_BORDER, CORNER_RADIUS, 1, Vector4(8, 8, 8, 8), 1.0, 3)
	var inset := build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_BORDER, 4, 1, Vector4(8, 6, 8, 6))
	var focus := build_flat_stylebox(Color.TRANSPARENT, COLOR_ACTION, 5, 2)
	var selected := build_flat_stylebox(COLOR_HOVER, COLOR_BORDER_SELECTED, 4, 1, Vector4(8, 6, 8, 6))
	var hover := build_flat_stylebox(COLOR_HOVER, COLOR_ACTION, 4, 1, Vector4(8, 6, 8, 6))
	for type_name in ["Control", "Label", "Button", "OptionButton", "MenuButton", "MenuBar", "CheckBox", "CheckButton", "LineEdit", "TextEdit", "CodeEdit", "ItemList", "Tree", "PopupMenu", "ProgressBar", "TabBar", "TabContainer", "TooltipLabel"]:
		result.set_color("font_color", type_name, COLOR_TEXT)
		result.set_color("font_hover_color", type_name, COLOR_TEXT)
		result.set_color("font_focus_color", type_name, COLOR_TEXT)
		result.set_color("font_disabled_color", type_name, COLOR_TEXT_DISABLED)
		result.set_font_size("font_size", type_name, FONT_SIZE)
	for type_name in ["Button", "OptionButton", "MenuButton", "MenuBar", "CheckBox", "CheckButton", "TabBar", "TabContainer"]:
		result.set_font("font", type_name, UiTokens.font_body(UiTokens.WEIGHT_MEDIUM))
	for type_name in ["Panel", "PanelContainer", "PopupPanel", "PopupMenu", "AcceptDialog", "ConfirmationDialog"]:
		result.set_stylebox("panel", type_name, panel)
	result.set_stylebox("panel", "TooltipPanel", build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_BORDER, 5, 1, Vector4(8, 8, 8, 8), 1.0, 3))
	result.set_font_size("font_size", "TooltipLabel", 13)
	result.set_stylebox("embedded_border", "Window", panel)
	result.set_stylebox("embedded_unfocused_border", "Window", panel)
	result.set_color("title_color", "Window", COLOR_TEXT)
	result.set_font("title_font", "Window", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	result.set_font_size("title_font_size", "Window", FONT_SIZE)
	for type_name in ["Button", "OptionButton", "MenuButton", "MenuBar"]:
		_set_button_theme(result, type_name)
	for type_name in ["CheckBox", "CheckButton"]:
		_set_button_theme(result, type_name)
		for state in ["normal", "pressed", "disabled"]:
			result.set_stylebox(state, type_name, build_flat_stylebox(Color.TRANSPARENT, Color.TRANSPARENT, 4, 0, Vector4(4, 4, 4, 4)))
	for type_name in ["LineEdit", "TextEdit", "CodeEdit"]:
		result.set_stylebox("normal", type_name, inset)
		result.set_stylebox("read_only", type_name, build_flat_stylebox(COLOR_PANEL, COLOR_BORDER, 4, 1, Vector4(8, 6, 8, 6)))
		result.set_stylebox("focus", type_name, focus)
		result.set_color("font_placeholder_color", type_name, COLOR_TEXT_DISABLED)
		result.set_color("font_uneditable_color", type_name, COLOR_TEXT_MUTED)
		result.set_color("font_readonly_color", type_name, COLOR_TEXT_MUTED)
		result.set_color("caret_color", type_name, COLOR_ACTION)
		result.set_color("selection_color", type_name, Color(COLOR_ACTION, 0.3))
		result.set_color("font_selected_color", type_name, COLOR_TEXT)
	result.set_stylebox("hover", "PopupMenu", hover)
	result.set_color("font_hover_color", "PopupMenu", COLOR_TEXT)
	result.set_color("font_accelerator_color", "PopupMenu", COLOR_TEXT_MUTED)
	result.set_color("font_separator_color", "PopupMenu", COLOR_TEXT_MUTED)
	result.set_constant("v_separation", "PopupMenu", SPACING)
	for type_name in ["HSeparator", "VSeparator"]:
		result.set_stylebox("separator", type_name, build_flat_stylebox(COLOR_BORDER, COLOR_BORDER, 0, 0))
		result.set_constant("separation", type_name, SPACING)
	result.set_stylebox("separator", "PopupMenu", build_flat_stylebox(COLOR_BORDER, COLOR_BORDER, 0, 0, Vector4(0, 1, 0, 1)))
	for type_name in ["ItemList", "Tree"]:
		result.set_stylebox("panel", type_name, inset)
		result.set_stylebox("focus", type_name, focus)
		result.set_stylebox("selected", type_name, selected)
		result.set_stylebox("selected_focus", type_name, selected)
		result.set_stylebox("hovered", type_name, hover)
		result.set_stylebox("cursor", type_name, focus)
		result.set_stylebox("cursor_unfocused", type_name, build_flat_stylebox(Color.TRANSPARENT, COLOR_BORDER_SELECTED, 4, 1))
		result.set_color("font_selected_color", type_name, COLOR_TEXT)
	result.set_stylebox("title_button_normal", "Tree", panel)
	result.set_stylebox("title_button_hover", "Tree", hover)
	result.set_stylebox("title_button_pressed", "Tree", selected)
	for type_name in ["TabBar", "TabContainer"]:
		result.set_stylebox("tab_unselected", type_name, build_flat_stylebox(COLOR_PANEL, COLOR_BORDER, 4, 1, Vector4(8, 6, 8, 6)))
		result.set_stylebox("tab_selected", type_name, selected)
		result.set_stylebox("tab_hovered", type_name, hover)
		result.set_stylebox("tab_disabled", type_name, build_flat_stylebox(COLOR_PANEL, COLOR_BORDER, 4, 1, Vector4(8, 6, 8, 6)))
		result.set_stylebox("tab_focus", type_name, focus)
		result.set_color("font_selected_color", type_name, COLOR_TEXT)
		result.set_color("font_unselected_color", type_name, COLOR_TEXT_MUTED)
		result.set_color("font_hovered_color", type_name, COLOR_TEXT)
	result.set_stylebox("panel", "TabContainer", panel)
	result.set_stylebox("panel", "ScrollContainer", build_flat_stylebox(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0))
	result.set_stylebox("focus", "ScrollContainer", focus)
	for type_name in ["HScrollBar", "VScrollBar"]:
		result.set_stylebox("scroll", type_name, build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_PANEL_SELECTED, 4, 0, Vector4(4, 4, 4, 4)))
		result.set_stylebox("scroll_focus", type_name, focus)
		result.set_stylebox("grabber", type_name, build_flat_stylebox(COLOR_BORDER, COLOR_BORDER, 4, 0, Vector4(4, 4, 4, 4)))
		result.set_stylebox("grabber_highlight", type_name, build_flat_stylebox(COLOR_HOVER, COLOR_ACTION, 4, 0, Vector4(4, 4, 4, 4)))
		result.set_stylebox("grabber_pressed", type_name, build_flat_stylebox(COLOR_ACTION, COLOR_ACTION, 4, 0, Vector4(4, 4, 4, 4)))
	for type_name in ["HSlider", "VSlider"]:
		result.set_stylebox("slider", type_name, build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_BORDER, 3, 1, Vector4(3, 3, 3, 3)))
		result.set_stylebox("grabber_area", type_name, build_flat_stylebox(COLOR_ACTION.darkened(0.2), COLOR_ACTION, 3, 0))
		result.set_stylebox("grabber_area_highlight", type_name, build_flat_stylebox(COLOR_ACTION, COLOR_ACTION, 3, 0))
	result.set_stylebox("background", "ProgressBar", build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_BORDER, 4, 1, Vector4.ZERO))
	result.set_stylebox("fill", "ProgressBar", build_flat_stylebox(COLOR_ACCENT, COLOR_ACCENT, 3, 0))
	for type_name in ["HBoxContainer", "VBoxContainer"]:
		result.set_constant("separation", type_name, SPACING)
	result.set_constant("h_separation", "GridContainer", SPACING)
	result.set_constant("v_separation", "GridContainer", SPACING)
	result.set_color("default_color", "RichTextLabel", COLOR_TEXT)
	result.set_color("selection_color", "RichTextLabel", Color(COLOR_ACTION, 0.3))
	result.set_stylebox("focus", "RichTextLabel", focus)
	for font_key in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
		result.set_font_size(font_key, "RichTextLabel", FONT_SIZE)
	result.set_font("normal_font", "RichTextLabel", UiTokens.font_body(UiTokens.WEIGHT_REGULAR))
	result.set_font("bold_font", "RichTextLabel", UiTokens.font_body(UiTokens.WEIGHT_SEMIBOLD))
	_native_theme = result
	return _native_theme


## UI-Baukasten „Panzerplatte“ (UI_BAUKASTEN_2026_12_06): Rahmen, Knoepfe, Felder und Lämpchen als 9-Slice-Theme.
## Vorerst nur im Pilotfenster (Werkstatt) aktiv, siehe UiShellDrawer.KIT_PILOT_IDS und UiKit.apply.
static func get_kit_theme() -> Theme:
	return UiKit.get_theme()


static func apply_screen(root: Control) -> void:
	if root != null and root.theme != get_theme():
		root.theme = get_theme()
	if root is PanelContainer:
		# Includes pooled NPC cards whose own state styles remain authoritative.
		decorate_panel(root, "card")


static func decorate_panel(control: Control, variant: String = "frame", selected: bool = false) -> void:
	REFERENCE_PANEL_FRAME_SCRIPT.decorate(control, variant, selected)


## Überschriften-Schrift: Barlow Condensed SemiBold (aus UiTokens).
static func get_heading_font() -> Font:
	if _heading_font == null:
		_heading_font = UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD)
	return _heading_font


static func style_section_heading(label: Label, font_size: int = 20) -> void:
	_style_heading(label, font_size, "section")


static func style_screen_heading(label: Label, font_size: int = 26) -> void:
	_style_heading(label, font_size, "screen")


static func _style_heading(label: Label, font_size: int, kind: String) -> void:
	if label == null:
		return
	_override_font(label, "font", get_heading_font())
	_override_font_size(label, "font_size", font_size)
	_override_color(label, "font_color", COLOR_TEXT)
	_override_color(label, "font_shadow_color", COLOR_TEXT_DARK)
	_override_constant(label, "shadow_offset_y", 1)
	label.set_meta("native_heading_kind", kind)


static func _set_button_theme(result: Theme, type_name: String) -> void:
	result.set_stylebox("normal", type_name, build_flat_stylebox(COLOR_PANEL_ALT, COLOR_BORDER, 5, 1, Vector4(8, 6, 8, 6)))
	result.set_stylebox("hover", type_name, build_flat_stylebox(COLOR_HOVER, COLOR_ACTION, 5, 1, Vector4(8, 6, 8, 6)))
	result.set_stylebox("pressed", type_name, build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_ACTION, 5, 1, Vector4(8, 6, 8, 6)))
	result.set_stylebox("hover_pressed", type_name, build_flat_stylebox(COLOR_HOVER, COLOR_ACTION, 5, 1, Vector4(8, 6, 8, 6)))
	result.set_stylebox("disabled", type_name, build_flat_stylebox(COLOR_PANEL, COLOR_BORDER, 5, 1, Vector4(8, 6, 8, 6)))
	result.set_stylebox("focus", type_name, build_flat_stylebox(Color.TRANSPARENT, COLOR_ACTION, 5, 2))
	result.set_color("font_pressed_color", type_name, COLOR_TEXT)
	result.set_color("font_hover_pressed_color", type_name, COLOR_TEXT)
	result.set_font_size("font_size", type_name, BUTTON_FONT_SIZE)
	result.set_constant("h_separation", type_name, SPACING)


static func style_action_tile(button: Button, selected: bool = false, primary: bool = false) -> void:
	if button == null:
		return
	_style_command_button(button, "accent" if primary else ("selected" if selected else "neutral"), Vector4(4, 4, 4, 4), 11)
	button.custom_minimum_size = ACTION_TILE_SIZE
	_override_constant(button, "icon_max_width", 24)


static func status_color(status_key: String) -> Color:
	match status_key.strip_edges().to_lower():
		"success", "ready", "go", "active":
			return COLOR_SUCCESS
		"warning", "contact", "suppressed", "pending":
			return COLOR_WARNING
		"danger", "critical", "pinned", "blocked":
			return COLOR_DANGER
		"selected":
			return COLOR_BORDER_SELECTED
		"accent", "command", "transit", "transport":
			return COLOR_ACCENT
		_:
			return COLOR_NEUTRAL


static func style_card(panel: PanelContainer, selected: bool = false) -> void:
	if panel == null:
		return
	_override_stylebox(
		panel,
		"panel",
		build_flat_stylebox(
			COLOR_HOVER if selected else COLOR_PANEL_ALT,
			COLOR_BORDER_SELECTED if selected else COLOR_BORDER,
			CORNER_RADIUS,
			1,
			CARD_PADDING,
			1.0,
			2
		)
	)
	decorate_panel(panel, "card", selected)


static func style_badge(label: Label, status_key: String) -> void:
	if label == null:
		return
	var color := status_color(status_key)
	_override_stylebox(label, "normal", build_flat_stylebox(color, color, 6, 1, BADGE_PADDING, 0.16))
	_override_color(label, "font_color", color)
	_override_font_size(label, "font_size", 11)


static func style_label(label: Label, muted: bool = false, font_size: int = 13) -> void:
	if label == null:
		return
	_override_color(label, "font_color", COLOR_TEXT_MUTED if muted else COLOR_TEXT)
	_override_font_size(label, "font_size", font_size)


static func style_command_button(button: Button, status_key: String = "neutral") -> void:
	_style_command_button(button, status_key, Vector4(8, 4, 8, 4), BUTTON_FONT_SIZE)


static func _style_command_button(button: Button, status_key: String, content_margin: Vector4, font_size: int) -> void:
	if button == null:
		return
	var shared_theme := get_theme()
	if button.theme != shared_theme:
		button.theme = shared_theme
	# Handeln = AMBER (Schrift darauf INK); Auswahl = Rand AMBER; Gefahr = RED; bereit = GREEN.
	var primary := status_key in ["accent", "command", "go"]
	var normal_fill := COLOR_ACTION if primary else (COLOR_HOVER if status_key == "selected" else COLOR_PANEL_ALT)
	var border := COLOR_BORDER_SELECTED if (status_key == "selected" or primary) else COLOR_BORDER
	var normal_text := COLOR_TEXT_DARK if primary else COLOR_TEXT
	if status_key == "danger":
		normal_fill = COLOR_DANGER
		normal_text = COLOR_TEXT_DARK
	elif status_key == "success":
		normal_fill = COLOR_SUCCESS
		normal_text = COLOR_TEXT_DARK
	elif status_key == "warning":
		border = COLOR_WARNING
	var neutral := not primary and status_key not in ["danger", "success"]
	var hover_fill := COLOR_HOVER if neutral else normal_fill.lightened(0.08)
	_override_stylebox(button, "normal", build_flat_stylebox(normal_fill, border, 5, 1, content_margin))
	_override_stylebox(button, "hover", build_flat_stylebox(hover_fill, COLOR_ACTION, 5, 1, content_margin))
	_override_stylebox(button, "pressed", build_flat_stylebox(normal_fill.darkened(0.12), COLOR_ACTION, 5, 1, content_margin))
	_override_stylebox(button, "hover_pressed", button.get_theme_stylebox("pressed"))
	_override_stylebox(button, "disabled", build_flat_stylebox(COLOR_PANEL, COLOR_BORDER, 5, 1, content_margin))
	_override_stylebox(button, "focus", build_flat_stylebox(Color.TRANSPARENT, COLOR_ACTION, 5, 2))
	_override_color(button, "font_color", normal_text)
	_override_color(button, "font_hover_color", normal_text)
	_override_color(button, "font_pressed_color", normal_text)
	_override_color(button, "font_focus_color", normal_text)
	_override_color(button, "font_hover_pressed_color", normal_text)
	_override_color(button, "font_disabled_color", COLOR_TEXT_DISABLED)
	_override_font_size(button, "font_size", font_size)
	if button is OptionButton:
		var popup := (button as OptionButton).get_popup()
		if popup.theme != shared_theme:
			popup.theme = shared_theme


static func style_progress_bar(progress_bar: ProgressBar, status_key: String = "neutral") -> void:
	if progress_bar == null:
		return
	var color := status_color(status_key)
	_override_stylebox(progress_bar, "background", build_flat_stylebox(COLOR_PANEL_SELECTED, COLOR_BORDER, 6, 1, Vector4.ZERO))
	_override_stylebox(progress_bar, "fill", build_flat_stylebox(color, color, 5, 0, Vector4.ZERO))


# Check the real owned override rather than a remembered style signature. This
# avoids redundant engine notifications while still repairing external changes.
static func _override_stylebox(control: Control, item: String, value: StyleBox) -> void:
	if not control.has_theme_stylebox_override(item) or control.get_theme_stylebox(item) != value:
		control.add_theme_stylebox_override(item, value)


static func _override_font(control: Control, item: String, value: Font) -> void:
	if not control.has_theme_font_override(item) or control.get_theme_font(item) != value:
		control.add_theme_font_override(item, value)


static func _override_font_size(control: Control, item: String, value: int) -> void:
	if not control.has_theme_font_size_override(item) or control.get_theme_font_size(item) != value:
		control.add_theme_font_size_override(item, value)


static func _override_color(control: Control, item: String, value: Color) -> void:
	if not control.has_theme_color_override(item) or control.get_theme_color(item) != value:
		control.add_theme_color_override(item, value)


static func _override_constant(control: Control, item: String, value: int) -> void:
	if not control.has_theme_constant_override(item) or control.get_theme_constant(item) != value:
		control.add_theme_constant_override(item, value)


static func build_flat_stylebox(fill_color: Color, border_color: Color, radius: int = CORNER_RADIUS, border_width: int = 1, content_margin: Vector4 = Vector4.ZERO, alpha: float = 1.0, shadow_size: int = 0) -> StyleBoxFlat:
	var cache_key: String = _build_flat_stylebox_cache_key(fill_color, border_color, radius, border_width, content_margin, alpha) + "|%d" % shadow_size
	if _flat_stylebox_cache.has(cache_key):
		return _flat_stylebox_cache[cache_key] as StyleBoxFlat
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = Color(fill_color, fill_color.a * alpha)
	stylebox.border_color = border_color
	stylebox.border_width_left = border_width
	stylebox.border_width_top = border_width
	stylebox.border_width_right = border_width
	stylebox.border_width_bottom = border_width
	stylebox.corner_radius_top_left = radius
	stylebox.corner_radius_top_right = radius
	stylebox.corner_radius_bottom_left = radius
	stylebox.corner_radius_bottom_right = radius
	stylebox.content_margin_left = content_margin.x
	stylebox.content_margin_top = content_margin.y
	stylebox.content_margin_right = content_margin.z
	stylebox.content_margin_bottom = content_margin.w
	stylebox.shadow_size = shadow_size
	stylebox.shadow_color = Color(0, 0, 0, 0.24)
	stylebox.shadow_offset = Vector2(0, 2) if shadow_size > 0 else Vector2.ZERO
	_flat_stylebox_cache[cache_key] = stylebox
	return stylebox


## Frische Flächenbox (nicht geteilt, der Aufrufer darf sie noch ändern): Fläche, Rand, Eckradius UiTokens.RADIUS.
## content_margin: links, oben, rechts, unten. Paket O4: ersetzt selbstgebaute StyleBoxFlat in Bildschirmen.
static func new_box(fill_color: Color, border_color: Color, border_width: int = 1, content_margin: Vector4 = Vector4.ZERO, radius: int = UiTokens.RADIUS) -> StyleBoxFlat:
	return build_flat_stylebox(fill_color, border_color, radius, border_width, content_margin).duplicate() as StyleBoxFlat


## Wie new_box, mit Schatten (Entwurf E1): shadow_size = Unschärfe in Pixeln, offset_y = Versatz nach unten, alpha = Deckkraft von Schwarz.
## Tafeln: 8 / 2 / 0,35. Schwebendes Gerät: 20 / 6 / 0,45.
static func new_shadow_box(fill_color: Color, border_color: Color, border_width: int, content_margin: Vector4, radius: int, shadow_size: int, offset_y: int, alpha: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = new_box(fill_color, border_color, border_width, content_margin, radius)
	box.shadow_size = shadow_size
	box.shadow_offset = Vector2(0.0, float(offset_y))
	box.shadow_color = Color(0.0, 0.0, 0.0, alpha)
	return box


static func get_stylebox_cache_snapshot() -> Dictionary:
	return {
		"flat_stylebox_cache_count": _flat_stylebox_cache.size(),
		"stylebox_reuse_enabled": true,
		"cache_keys": _flat_stylebox_cache.keys(),
	}


static func clear_stylebox_cache() -> void:
	_flat_stylebox_cache.clear()


static func _build_flat_stylebox_cache_key(fill_color: Color, border_color: Color, radius: int, border_width: int, content_margin: Vector4, alpha: float) -> String:
	return "%s|%s|%d|%d|%.2f,%.2f,%.2f,%.2f|%.3f" % [
		fill_color.to_html(true),
		border_color.to_html(true),
		radius,
		border_width,
		content_margin.x,
		content_margin.y,
		content_margin.z,
		content_margin.w,
		alpha,
	]

extends RefCounted
## Small cached app theme; does not alter the surrounding game or personnel UI.
## Seit Paket O1 (29.11.2026): Farben und Schriften nur aus UiTokens (Barlow / Barlow Condensed statt Rajdhani).
## Alt -> Aufgabe: INK 08151e -> INK | PANEL 10242d -> SURFACE_1 | TEXT e0edf0 -> TEXT | MUTED 9fbac5 -> TEXT_MUTED
## AMBER edbb6c -> AMBER | PRIMARY_FILL b6833f -> AMBER | DISABLED_TEXT d9c9a8 -> TEXT_MUTED (TEXT_DISABLED reicht auf dem Hauptknopf nicht fuer 4,5 : 1)
static var BODY: Font = UiTokens.font_body(UiTokens.WEIGHT_MEDIUM)
static var HEADING: Font = UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD)
const INK: Color = UiTokens.INK
const PANEL: Color = UiTokens.SURFACE_1
const TEXT: Color = UiTokens.TEXT
const MUTED: Color = UiTokens.TEXT_MUTED
const AMBER: Color = UiTokens.AMBER
const PRIMARY_FILL: Color = UiTokens.AMBER
const DISABLED_TEXT: Color = UiTokens.TEXT_MUTED
const BACKGROUNDS = preload("res://scripts/assets/background_image_catalog.gd")
static var _pictures: Dictionary = {}
static var _theme: Theme
static var _styles: Dictionary = {}

static func box(id: String = "panel") -> StyleBoxFlat:
	if _styles.has(id): return _styles[id]
	var style := StyleBoxFlat.new()
	style.bg_color = INK if id == "shell" else PANEL
	style.border_color = UiTokens.LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(1)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	if id == "hover": style.bg_color = UiTokens.SURFACE_3; style.border_color = AMBER
	if id == "pressed": style.bg_color = UiTokens.SURFACE_2; style.border_color = AMBER
	if id == "focus": style.bg_color = Color.TRANSPARENT; style.border_color = AMBER; style.set_border_width_all(2)
	if id == "primary": style.bg_color = PRIMARY_FILL; style.border_color = AMBER
	# Hauptknopf: dieselbe Farbe in allen Zustaenden (hover heller, pressed dunkler, disabled entsaettigt), nie das graublaue Standardfeld.
	if id == "primary_hover": style.bg_color = PRIMARY_FILL.lightened(0.14); style.border_color = AMBER.lightened(0.2)
	# Gedrueckt: nur so viel dunkler, dass die dunkle Schrift mit mindestens 4,5 : 1 lesbar bleibt (der Rand zeigt den Druck zusaetzlich).
	if id == "primary_pressed": style.bg_color = PRIMARY_FILL.darkened(0.08); style.border_color = AMBER.lightened(0.4); style.set_border_width_all(2)
	# Gesperrt: dunkle, entsaettigte Flaeche im Farbton des Knopfes (aus AMBER abgeleitet) mit Schrift TEXT_MUTED, Kontrast mindestens 4,5 : 1.
	if id == "primary_disabled": style.bg_color = Color.from_hsv(PRIMARY_FILL.h, PRIMARY_FILL.s * 0.4, PRIMARY_FILL.v * 0.3); style.border_color = UiTokens.LINE
	if id == "primary_focus": style.bg_color = Color.TRANSPARENT; style.border_color = AMBER.lightened(0.4); style.set_border_width_all(2)
	_styles[id] = style
	return style

static func get_theme() -> Theme:
	if _theme != null: return _theme
	_theme = Theme.new()
	_theme.default_font = BODY
	_theme.default_font_size = 17
	_theme.set_color("font_color", "Label", TEXT)
	for type in ["Button", "OptionButton"]:
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			_theme.set_stylebox(state, type, box(state))
		_theme.set_color("font_color", type, TEXT)
		_theme.set_color("font_disabled_color", type, UiTokens.TEXT_DISABLED)
	_theme.set_stylebox("panel", "PanelContainer", box())
	_theme.set_stylebox("panel", "Tree", box("shell"))
	_theme.set_stylebox("selected", "Tree", box("pressed"))
	_theme.set_stylebox("selected_focus", "Tree", box("pressed"))
	_theme.set_stylebox("focus", "Tree", box("focus"))
	_theme.set_color("font_color", "Tree", TEXT)
	_theme.set_color("font_selected_color", "Tree", TEXT)
	_theme.set_constant("v_separation", "Tree", 8)
	_theme.set_constant("h_separation", "Tree", 5)
	return _theme

static func primary(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box("primary"))
	for state in ["hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, box("primary_" + state))
	button.add_theme_stylebox_override("hover_pressed", box("primary_pressed"))
	button.add_theme_color_override("font_color", INK)
	for font_state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(font_state, INK)
	button.add_theme_color_override("font_disabled_color", DISABLED_TEXT)
	button.add_theme_font_override("font", HEADING)

static func location_picture(location_id: String) -> Texture2D:
	if location_id == "satellite_crash": return _picture("mission_satellite_recovery")
	return _picture(_default_location_picture_id(location_id))

static func job_picture(job_id: String, location_id: String) -> Texture2D:
	# A shared/custom destination must not give another job the satellite art.
	return _picture("mission_satellite_recovery" if job_id == "satellite_recovery" else _default_location_picture_id(location_id))

static func _default_location_picture_id(location_id: String) -> String:
	var background_id := "mission_select_desert_outpost"
	if location_id == "homebase" or location_id == "polisa": background_id = "multiplayer_lobby_hangar"
	elif location_id == "distress_orbit": background_id = "loading_asteroid_flight"
	return background_id

static func _picture(background_id: String) -> Texture2D:
	if not _pictures.has(background_id): _pictures[background_id] = BACKGROUNDS.load_texture(background_id)
	return _pictures[background_id] as Texture2D

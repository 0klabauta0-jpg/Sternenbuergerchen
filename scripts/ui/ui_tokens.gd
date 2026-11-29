class_name UiTokens
extends RefCounted
## Stilquelle der Oberfläche (Strang UI-Überarbeitung, 29.11.2026): Farben, Schriftgrößen, Abstände, Zeiten, Schriften.
## Nur Konstanten und zwei Schrift-Zugriffe. Wird zunächst nur vom Hauptmenü benutzt; andere Bildschirme folgen später.

# Farben
const INK: Color = Color("071a22")
const SURFACE_1: Color = Color("0c2630")
const SURFACE_2: Color = Color("133640")
const SURFACE_3: Color = Color("1c4650")
const LINE: Color = Color("2f5560")
const TEXT: Color = Color("f1ebdc")
const TEXT_MUTED: Color = Color("a3b9bd")
const TEXT_DISABLED: Color = Color("7d949a")
const AMBER: Color = Color("efb65a")
const TEAL: Color = Color("4fc6c4")
const GREEN: Color = Color("7bd66b")
const RED: Color = Color("f0625f")
const TERMINAL_TEXT: Color = Color("7dffa0")
const TERMINAL_BG: Color = Color("06180f")

# Schriftgrößen
const FONT_14: int = 14
const FONT_16: int = 16
const FONT_20: int = 20
const FONT_26: int = 26
const FONT_34: int = 34

# Ecken
const RADIUS: int = 4
const RADIUS_CHIP: int = 2

# Abstände
const SPACE_4: int = 4
const SPACE_8: int = 8
const SPACE_12: int = 12
const SPACE_16: int = 16
const SPACE_24: int = 24

# Höhen
const H_COMPACT: int = 28
const H_NORMAL: int = 36
const H_PRIMARY: int = 44

# Zeiten in Sekunden
const T_100: float = 0.10
const T_150: float = 0.15
const T_200: float = 0.20
const T_300: float = 0.30

# Schriftschnitte
const WEIGHT_REGULAR: int = 400
const WEIGHT_MEDIUM: int = 500
const WEIGHT_SEMIBOLD: int = 600

const FONT_DIR: String = "res://Assets/curated/ui_fonts/"

static var _font_cache: Dictionary = {}


## Fließtext und Beschriftungen: Barlow (400, 500, 600).
static func font_body(weight: int = WEIGHT_REGULAR) -> Font:
	var file: String = "Barlow-Regular.ttf"
	if weight >= WEIGHT_SEMIBOLD:
		file = "Barlow-SemiBold.ttf"
	elif weight >= WEIGHT_MEDIUM:
		file = "Barlow-Medium.ttf"
	return _load_font(file)


## Überschriften und Knopfschrift: Barlow Condensed (500, 600; leichtere Schnitte fallen auf 500).
static func font_heading(weight: int = WEIGHT_SEMIBOLD) -> Font:
	var file: String = "BarlowCondensed-Medium.ttf"
	if weight >= WEIGHT_SEMIBOLD:
		file = "BarlowCondensed-SemiBold.ttf"
	return _load_font(file)


static func _load_font(file: String) -> Font:
	if _font_cache.has(file):
		return _font_cache[file] as Font
	var font: Font = load(FONT_DIR + file) as Font
	if font == null:
		font = ThemeDB.fallback_font
	_font_cache[file] = font
	return font

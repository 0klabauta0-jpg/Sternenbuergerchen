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
## Gehäuse des schwebenden Geräts (Smart Mobile), Entwurf E1.
const DEVICE_BEZEL: Color = Color("04111a")

# Kartenfarben (Inhalt, keine Bedienfarben) – Paket O4 Teil A: Basis, Weltraum-Hintergrund, Trupp-Streifen
const MAP_SPACE_BG: Color = Color("07131f")
const MAP_SPACE_STAR: Color = Color(0.65, 0.82, 0.91)
const MAP_ORBIT_LINE: Color = Color(0.48, 0.81, 0.87)
const MAP_MOON_ROCK: Color = Color("778c9a")
const MAP_MOON_CRATER: Color = Color("556e7c")
const MAP_MOON_CRATER_LIGHT: Color = Color("617a88")
const MAP_PLANET_ROCK: Color = Color("866349")
const MAP_PLANET_OCEAN: Color = Color("2e7785")
const MAP_PLANET_LAND: Color = Color("729887")
const MAP_PLANET_HALO: Color = Color(0.15, 0.55, 0.72)
const MAP_WARP_TRAIL: Color = Color(0.35, 0.85, 1.0)
const MAP_BASE_FLOOR: Color = Color("777f72")
const MAP_BASE_WALL: Color = Color("cfc8ae")
const MAP_BASE_TRIM: Color = Color("376b75")
const MAP_BASE_EDGE: Color = Color("777c6b")
const MAP_BASE_COT: Color = Color(0.25, 0.37, 0.32)
const MAP_BASE_PLOT: Color = Color("d6ba71")
const MAP_DRONE_BODY: Color = Color("cbd4c5")
const MAP_DRONE_PLATE: Color = Color("326a69")
const MAP_DRONE_LIGHT: Color = Color("2ac6c7")
const MAP_TEAM_1: Color = Color("e8a33d")
const MAP_TEAM_2: Color = Color("5fb0e8")
const MAP_TEAM_3: Color = Color("c07ee8")
const MAP_TEAM_4: Color = Color("7ee89a")
const MAP_TEAM_5: Color = Color("e86f6f")
const MAP_TEAM_6: Color = Color("e8e06f")
const MAP_WORLD_AMBIENT: Color = Color("879cb9")
const MAP_WORLD_SUN_LIGHT: Color = Color("ffecd9")
const MAP_SHIP_HULL: Color = Color("c9cbbd")
const MAP_GROUND_DEFAULT: Color = Color("344f3f")

# Schriftgrößen
const FONT_14: int = 14
const FONT_16: int = 16
const FONT_20: int = 20
const FONT_26: int = 26
const FONT_34: int = 34

# Ecken
const RADIUS: int = 4
const RADIUS_CHIP: int = 2
## Schwebendes Gerät (Entwurf E1): Gehäuse und Bildschirm darin.
const RADIUS_DEVICE: int = 18
const RADIUS_DEVICE_SCREEN: int = 10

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

extends RefCounted
## Paket L1 (Gelaende Stufe 4): Hoehenfunktion der Landschaft. NUR Darstellung: Wege, Sicht, Deckung,
## Feldauswahl und Figurenhoehe rechnen weiter auf den Hexfeldern und werden hier nicht beruehrt.
##
## hoehe(x, z) haengt nur von den Kartendaten und der Lage ab (kein Zufall ohne festen Kartensamen,
## keine Kamera). Feste Regel: im Umkreis von 0,2 Feldern um die Mitte jedes begehbaren Feldes ist
## hoehe genau stand_height * Hoehenschritt (Rampenfeld = Stufe + 0,5). Deckaufschlaege von Pads und
## Strassen kommen weiter von deren eigenen Modellen obendrauf (der Boden darunter ist "eben").
##
## Aufbau (Auftrag Abschnitt "Der Kern"):
## 1. Stufenkarte: jede Hoehe ist eine Summe von Stufen. Je Stufe ein Bild "Feld liegt mindestens so hoch"
##    (4 x 4 Punkte je Feld, als Kastenmittel je Feld gebacken) und weichgezeichnet (Kasten 1 Feld +
##    Catmull-Rom). Die Grenzlinie wird dadurch rund, der Saegezahn verschwindet.
## 2. Bild "Fels": an jedem Punkt der Anteil der naechsten Hoehenkanten, die gesperrt sind (1 = Wand,
##    0 = begehbare Boeschung/Rampe), ebenso weichgezeichnet.
## 3. Hang oder Wand: niedriger Fels = weicher Uebergang (etwa ein Feld), hoher Fels = Wandprofil ueber
##    den Abstand zur Kante: scharfe Oberkante, geneigte Wand (hoechstens 0,3 Felder), flacher Schuttfuss.
## 4. Verschobene Kante (ruhiges Rauschen, hoechstens 0,22 Felder, an Waenden 0,10, nicht wo "eben").
## 5. Kleinrelief (Bodenwellen, Duenenrippen auf Sand, staerker auf nicht begehbaren Feldern).
## 6. Bild "eben": Strasse, Bruecke, Gebaeude, Pads.
## Danach wird die feste Regel per Mischung mit der exakten Standhoehe im Kernkreis erzwungen.
##
## Gesperrt/begehbar zwischen zwei Nachbarn: wie terrain_tile_data.gd (_allows_step ohne Registry).
## Auf explicit_hex_ramps_v1-Karten: Endpunkthoehe je Kante (Plateau = Stufe, Rampe bergauf = Stufe+1,
## bergab = Stufe, seitlich = Stufe+0,5); begehbar nur bei gleicher Endpunkthoehe beider Seiten.

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")

## Schalter "Gelaende: Landschaft / Hexfelder". Vorgabe AUS. Umgebungsvariable (nur Pruefer/Aufnahmen) geht vor.
const ENV_SWITCH := "SB_GELAENDE_LANDSCHAFT"
const SETTINGS_KEY := "terrain_landscape"
static var _switch_state: int = -1

const ROW := 0.8660254037844386          # Abstand zweier Hexreihen = Hoehe einer groben Zelle
const DX := 0.25                         # feines Raster: 4 Punkte je Feld in x
const DZ := 0.21650635094610965          # und 4 Punkte je Hexreihe in z
const CHUNK := 8                         # = GROUND_MULTIMESH_CHUNK_SIZE der Ansicht
const REGION_MARGIN := 1.8               # Felder um das Ladestueck (Ring fuer Normalen + Verschiebung; A2 R7: 0,8 -> 1,8 fuer Versatz/Glaettung am Massiv)
const REGION_CACHE := 384              # Ladezeit 29.11. (vorher 160): Anfangsausschnitt 182 Stuecke + Nachbarn ohne Neubau

## Feste Regel
const CORE_RADIUS := 0.2
const CORE_FADE := 0.3
const FLAT_CORE_RADIUS := 0.42
const FLAT_CORE_FADE := 0.5
## Wandprofil: Abstand d zur Kante in Feldern (positiv = obere Seite)
const WALL_TOP := 0.20
const WALL_MAX_WIDTH := 0.28
const WALL_MIN_WIDTH := 0.10
const WALL_TAN := 2.75                   # tan(70 Grad)
const TALUS_WIDTH := 0.26
const TALUS_SHARE := 0.28
const TALUS_MIN := 0.10
const TALUS_MAX := 0.30
const GULLY := 0.06
const WARP_OPEN := 0.22
const WARP_WALL := 0.10
const BUMP := 0.03
const DUNE := 0.018
const ROCK_SHAPE := 0.15
## Paket A2 Stellschraube 1 (Schaukasten 29.11.): Massiv = nicht begehbares, sichtsperrendes Feld ohne Objekt ab Stufe 2. Nur
## Darstellung (Wege, Sicht, Figurenhoehe rechnen weiter mit der Stufe): die Wand wird hoeher gezeichnet (Stufe mal
## MASSIF_SCALE), die Oberkante in Bloecke gebrochen (Zellenrauschen statt weichem Rauschen: je Zelle ein fester Versatz,
## an den Zellgrenzen Kerben), die Wand bekommt Absaetze, oben liegt eine fast ebene Platte mit Plattenfugen.
## Fuer Massivfelder gibt es keine feste Regel (sie sind nicht begehbar).
## Paket A4 Schritt 1: Massiv und Oberseite kommen aus massif_layout.gd (Ringe, umschlossene begehbare Oberseite); die Hoehe der Karte
## wird 1:1 gezeichnet (MASSIF_SCALE 1,0, vorher 2,2), die Wandkrone buendig auf der Oberseitenstufe T, die Halde (Ring 1/2) hat ihre
## Hoehen in den Kartendaten (kein Absenken mehr hier). Die Oberseite (F_MASSIF_TOP) bekommt Platten/Farbe/Relief wie die A2-Hochflaeche,
## aber die feste Regel (Kernkreis exakt T * Hoehenschritt) gilt dort voll; auf Landeflaechen ist der Plattenversatz hoechstens 0,05.
const F_MASSIF_MIN_LEVEL := 2.0
const MASSIF_SCALE := 1.0
## Runde 7: Kante am Massiv aus einem staerker geglaetteten Stufenbild (Mittel ueber 5 Punkte im Abstand MASSIF_BLUR):
## die Sechseck-Zacken (Ringe im Abstand eines Feldes) verschwinden, Formen ab ~2 Feldern bleiben. Dazu ein grosser,
## langsamer Versatz der Kante (runder, wulstiger Umriss mit wenigen grossen Vorspruengen).
const MASSIF_BLUR := 0.55
const MASSIF_WARP := 0.35             # Runde 8 (R7 0,55): Oberkante ruhiger
const MASSIF_WARP_FREQ := 0.22
## Runde 4 (Stellschraube 1): Wand breiter fuer sichtbare Absaetze (R1 0,42, R2/R3 0,36), groessere Bloecke (R1-3 0,85),
## kaum Kerben (R1-3 0,16: Kante wirkte ausgefranst), zwei breite Absaetze statt drei schmaler (R1-3: 3 / 0,32).
const MASSIF_WALL_MAX := 0.50           # Wandbreite im Kantenmass d (sonst WALL_MAX_WIDTH): Platz fuer Absaetze
const BREAK_FREQ := 0.35                # Zellen etwa 3 Felder (Runde 8, R4-R7 0,50)
const BREAK_AMP := 0.09                 # Versatz der Kante je Zelle (Kantenmass d; Runde 8, R4-R7 0,13)
const NOTCH_AMP := 0.05                 # Kerbe an Zellgrenzen
const NOTCH_WIDTH := 0.10               # Breite der Kerbe (Zellmass)
const LEDGES := 3.0                     # Absaetze in der Wand (R4-R6 2; Runde 7 bei hoeherer Wand 3 kraeftige)
const LEDGE_SHARE := 0.45               # Anteil eines Wandbandes, der fast waagerecht ist
const PLATE_FREQ := 0.32                # Platten oben etwa 3 Felder
const PLATE_STEP := 0.13               # Hoehenversatz je Platte (Runde 8; R7 0,08, R1-R6 0,05)
const PLATE_BEVEL := 0.07              # Runde 8: Plattenrand leicht abgerundet (Absenkung an der Fuge)
const MASSIF_TOP_RELIEF := 0.25         # Anteil des Felsreliefs, der oben auf dem Massiv bleibt
## A4: auf Landeflaechen (Oberseite, Ring >= LAND_MIN_RING - LAND_MARGIN) Plattenversatz hoechstens 0,05 und kaum Kleinrelief.
const PLATE_STEP_LAND := 0.035
const PLATE_BEVEL_LAND := 0.0
const LAND_RELIEF := 0.25               # Anteil des Kleinreliefs (Bodenwellen, Felsform), der auf Landeflaechen bleibt
## Paket A2 Stellschraube 3 (Runde 2): Schuttfuss. Hoeherer, breiterer Hangfuss am Massiv; dazu ein Bild "Schuttfuss"
## (je Feld 1 am Massiv, 0,55 im zweiten, 0,15 im dritten Ring, weich wie die Flaggenbilder) fuer Farbe und Rinnen im
## Bodenshader (CUSTOM0.w, siehe landscape_chunk_mesh.gd). Begehbare Felder bleiben eben (feste Regel).
const MASSIF_TALUS_MAX := 0.35          # Runde 4: Halde (Runde 3) traegt den Fuss, Hangfuss an der Wand kleiner (R2/R3 0,75)
const MASSIF_TALUS_WIDTH := 0.14        # (R2/R3 0,30)
const APRON_RINGS := [0.0, 1.0, 0.55, 0.15]   # Index = Abstand in Feldern zum naechsten Massivfeld (0 = Massiv selbst)
## Paket A2 Runde 3 (Stellschraube 3, Vorschlag der Leitung): Die aeusseren Feldringe eines Massivs sind selbst gesperrt und
## ohne feste Regel - dort laeuft eine echte schraege Halde von der Wand bis auf Bodenhoehe aus, die Wand steht weiter innen.
## A4: die Haldenhoehen (Ring 1: 0,15 T, Ring 2: 0,35 T) stehen jetzt in den Kartendaten (massif_layout.gd halde_level); Ring nur von
## der tieferen (aeusseren) Seite gezaehlt. Kanten Boden-Halde und Halde-Halde zaehlen im Bild "Fels" nicht als Wand (weicher Hang),
## nur Halde innen - Wandkrone ist Wand. Ein Massiv braucht mindestens 2 + 2 Ringe Felder Breite, sonst bleibt nur Halde.
const MASSIF_GULLY_CUT := 0.75         # Runde 3 (Stellschraube 1): Anteil der feinen Rillen, der am Massiv wegfaellt

const F_EXISTS := 1
const F_WALK := 2
const F_FLAT := 4
const F_SAND := 8
const F_UNWALK := 16
const F_PAD := 32
const F_MASSIF := 64
## Paket A4: Oberseite eines Massivs (Randfeld + Oberseite, umschlossen, begehbar) und Landeflaeche (Landemitten + Rumpfrand).
const F_MASSIF_TOP := 128
const F_LAND := 256
## Paket A4: Wandkrone (Ring 3) eines Massivs mit Oberseite. Im Kernkreis wird die Hoehe nie unter T gezogen (Glaettung/Warp duerfen
## die Krone nur nach aussen verschieben).
const F_CROWN := 512
const TOP_FLOOR_DROP := 0.02
const CROWN_CORE := 0.3
const CROWN_FADE := 0.5
const RAMP_NONE := 255
const RAMP_BAD := 254
## Paket L4: Rand ausserhalb der Karte, in dem die Tabellen weiterlaufen (Felder ohne Karte tragen die Standhoehe des
## naechsten Kartenfeldes). Nur mit Kulisse (kulisse_enabled); ohne bleibt der Rand 1 Feld und faellt auf 0 ab (heutiges Bild).
const KULISSE_MARGIN := 12
const ENV_KULISSE := "SB_L4_KULISSE"

var height_step: float = 0.75
var cell_size: float = 1.0
var max_level: float = 1.0
var bake_msec: float = 0.0
var bake_parts: Dictionary = {}   # Ladezeit 29.11.: Teilzeiten des Backens (Pruefer/Messprobe)
var region_build_count: int = 0
var region_build_usec: int = 0
var tile_count: int = 0
var wall_edge_count: int = 0
var height_edge_count: int = 0
var map_seed: int = 0
## Paket L4: Kulisse (Ring hinter dem Kartenrand) an? Feld ohne Wand am Kartenrand.
var ext_on: bool = false
var plane_rect := Rect2()   # Mittelpunkte aller Kartenfelder in Ebenen-Koordinaten (x = q + r/2, z = r * ROW)

var _q_min: int = 0
var _r_min: int = 0
var _w: int = 0
var _h: int = 0
var _stand := PackedFloat32Array()
## Paket A2: gezeichnete Stufe (Massiv hoeher, sonst = _stand). Nur fuer die Bilder der Stufenkarte, nie fuer Wege/Kanten.
var _vis := PackedFloat32Array()
## Paket A2: Schuttfuss je Feld (APRON_RINGS nach Abstand zum Massiv).
var _apr := PackedFloat32Array()
var _stand_ext := PackedFloat32Array()
var _flags := PackedInt32Array()
var _ramp := PackedByteArray()
var _wall := PackedByteArray()
var _hdiff := PackedByteArray()
## Paket N2.1: wie _hdiff, aber ohne die gesperrten Seitenkanten von Rampenfeldern (Halbstufe). Nur fuer das Bild "Fels":
## Die Seitenkanten eines 1 Feld breiten Rampenfeldes zaehlten im weichgezeichneten Bild als Fels und gaben der begehbaren
## Rampe das Wandprofil. Wege, Sicht und der Rest rechnen weiter mit _hdiff/_wall.
var _fhdiff := PackedByteArray()
## Paket A2: Kanten zwischen gleicher Stufe, an denen nur das gezeichnete Massiv hoeher ist (zaehlen im Bild "Fels" als Wand).
var _vwall := PackedByteArray()
## Paket A2 Runde 3: Kanten an der Halde (im Bild "Fels" weich, auch wenn gesperrt) und Ring des Massivs (0 = Kern/kein Massiv).
var _vsoft := PackedByteArray()
var _halde := PackedByteArray()
var _explicit := PackedByteArray()
## Paket A4: Einteilung der Massive (massif_layout.gd), fuer Pruefer und Kulisse.
var _layout = null
var _tiles: Array = []
var _noise: FastNoiseLite
var _cell_value: FastNoiseLite
var _cell_edge: FastNoiseLite
var _plate: FastNoiseLite
var _plate_edge: FastNoiseLite
var _regions: Dictionary = {}
## Review GE8: letzte Nutzung je Region (Zaehlerstand); verdraengt wird die am laengsten nicht genutzte, nicht die aelteste.
var _region_used: Dictionary = {}
var _region_tick := 0
var _region_mutex := Mutex.new()
var _top_cache: Dictionary = {}
var _top_mutex := Mutex.new()

static var _cell_tables: Array = []
static var _dir_plane: Array = []


class Region:
	extends RefCounted
	var chunk := Vector2i.ZERO
	var ix0 := 0
	var iz0 := 0
	var nx := 0
	var nz := 0
	var cx0 := 0
	var cz0 := 0
	var ncx := 0
	var ncz := 0
	var base := 0.0
	var step_count := 0
	var step_size := PackedFloat32Array()
	var step_low := PackedFloat32Array()
	var f_steps: Array = []
	var f_num := PackedFloat32Array()
	var f_wgt := PackedFloat32Array()
	var c_flat := PackedFloat32Array()
	var c_sand := PackedFloat32Array()
	var c_unwalk := PackedFloat32Array()
	var c_massif := PackedFloat32Array()
	var c_apron := PackedFloat32Array()
	var c_top := PackedFloat32Array()
	var c_land := PackedFloat32Array()
	var has_top := false
	var has_land := false
	var has_apron := false
	var has_massif := false
	var has_wall := false
	var has_flat := false
	var has_sand := false
	var has_unwalk := false

	func fine(field: PackedFloat32Array, x: float, z: float) -> float:
		var fx := x / DX - 0.5 - float(ix0)
		var fz := z / DZ - 0.5 - float(iz0)
		var i := clampi(floori(fx), 0, nx - 2)
		var j := clampi(floori(fz), 0, nz - 2)
		var t := clampf(fx - float(i), 0.0, 1.0)
		var s := clampf(fz - float(j), 0.0, 1.0)
		var k := j * nx + i
		var a := field[k] + (field[k + 1] - field[k]) * t
		var b := field[k + nx] + (field[k + nx + 1] - field[k + nx]) * t
		return a + (b - a) * s

	func coarse(field: PackedFloat32Array, x: float, z: float) -> float:
		var fx := x - 0.5 - float(cx0)
		var fz := z / ROW - 0.5 - float(cz0)
		var i := clampi(floori(fx), 0, ncx - 2)
		var j := clampi(floori(fz), 0, ncz - 2)
		var t := clampf(fx - float(i), 0.0, 1.0)
		var s := clampf(fz - float(j), 0.0, 1.0)
		var k := j * ncx + i
		var a := field[k] + (field[k + 1] - field[k]) * t
		var b := field[k + ncx] + (field[k + ncx + 1] - field[k + ncx]) * t
		return a + (b - a) * s

	func fels(x: float, z: float) -> float:
		var wgt := fine(f_wgt, x, z)
		if wgt < 0.02:
			return 0.0
		return clampf(fine(f_num, x, z) / wgt, 0.0, 1.0)


# ---------------------------------------------------------------- Schalter

static func is_enabled() -> bool:
	var env := OS.get_environment(ENV_SWITCH).strip_edges()
	if env == "1":
		return true
	if env == "0":
		return false
	if _switch_state < 0:
		var contract = load("res://scripts/ui/game_settings_contract.gd")
		var settings: Dictionary = contract.call("load_settings")
		_switch_state = 1 if bool(settings.get(SETTINGS_KEY, true)) else 0
	return _switch_state == 1


static func set_enabled(on: bool) -> void:
	_switch_state = 1 if on else 0


## Paket L4: Kulisse (Ring um die Karte, Landmarken, ferne Tafelberge). Nur mit Landschaft; SB_L4_KULISSE=0 schaltet sie
## fuer Vergleichsaufnahmen aus (dann Stand L3: Wand am Kartenrand).
static func kulisse_enabled() -> bool:
	return OS.get_environment(ENV_KULISSE).strip_edges() != "0"


## Paket L3: "Gitter immer zeigen". Umgebungsvariable SB_GELAENDE_GITTER=1/0 (nur Pruefer/Aufnahmen) geht vor.
const ENV_GRID := "SB_GELAENDE_GITTER"
const GRID_SETTINGS_KEY := "terrain_grid_always"
static var _grid_state: int = -1


static func grid_always() -> bool:
	var env := OS.get_environment(ENV_GRID).strip_edges()
	if env == "1":
		return true
	if env == "0":
		return false
	if _grid_state < 0:
		var contract = load("res://scripts/ui/game_settings_contract.gd")
		var settings: Dictionary = contract.call("load_settings")
		_grid_state = 1 if bool(settings.get(GRID_SETTINGS_KEY, false)) else 0
	return _grid_state == 1


static func set_grid_always(on: bool) -> void:
	_grid_state = 1 if on else 0


# ---------------------------------------------------------------- Backen

## tiles: alle Felder der Karte. flat_cells: Vector2i -> beliebig (Deckaufschlag-Zellen der Ansicht: Pads, Strassen).
func configure(tiles: Array, p_height_step: float, p_cell_size: float, flat_cells: Dictionary, seed_text: String) -> void:
	var started := Time.get_ticks_usec()
	_ensure_tables()
	height_step = p_height_step
	cell_size = p_cell_size
	map_seed = absi(seed_text.hash()) % 1000003
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.seed = map_seed
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	# Paket A2: Zellenrauschen (gleiche Zellen fuer Wert und Grenzabstand), Platten groesser.
	_cell_value = _make_cellular(map_seed + 17, BREAK_FREQ, FastNoiseLite.RETURN_CELL_VALUE)
	_cell_edge = _make_cellular(map_seed + 17, BREAK_FREQ, FastNoiseLite.RETURN_DISTANCE2_SUB)
	_plate = _make_cellular(map_seed + 29, PLATE_FREQ, FastNoiseLite.RETURN_CELL_VALUE)
	_plate_edge = _make_cellular(map_seed + 29, PLATE_FREQ, FastNoiseLite.RETURN_DISTANCE2_SUB)
	_regions.clear()
	_region_used.clear()
	_top_cache.clear()
	tile_count = tiles.size()
	var low := Vector2i(2147483647, 2147483647)
	var high := Vector2i(-2147483647, -2147483647)
	for tile in tiles:
		low = low.min(tile.grid_position)
		high = high.max(tile.grid_position)
	if tiles.is_empty():
		low = Vector2i.ZERO
		high = Vector2i.ZERO
	ext_on = kulisse_enabled()
	var margin := KULISSE_MARGIN if ext_on else 1
	_q_min = low.x - margin
	_r_min = low.y - margin
	_w = high.x - low.x + 1 + 2 * margin
	_h = high.y - low.y + 1 + 2 * margin
	var count := _w * _h
	_stand = PackedFloat32Array()
	_stand.resize(count)
	_vis = PackedFloat32Array()
	_vis.resize(count)
	_flags = PackedInt32Array()
	_flags.resize(count)
	_ramp = PackedByteArray()
	_ramp.resize(count)
	_ramp.fill(RAMP_NONE)
	_wall = PackedByteArray()
	_wall.resize(count)
	_hdiff = PackedByteArray()
	_hdiff.resize(count)
	_fhdiff = PackedByteArray()
	_fhdiff.resize(count)
	_vwall = PackedByteArray()
	_vwall.resize(count)
	_vsoft = PackedByteArray()
	_vsoft.resize(count)
	_layout = null
	_halde = PackedByteArray()
	_halde.resize(count)
	_explicit = PackedByteArray()
	_explicit.resize(count)
	_tiles = []
	_tiles.resize(count)
	max_level = 1.0
	var px_min := INF
	var px_max := -INF
	var pz_min := INF
	var pz_max := -INF
	for tile in tiles:
		var cell: Vector2i = tile.grid_position
		var i := (cell.y - _r_min) * _w + (cell.x - _q_min)
		var plane_x: float = float(cell.x) + float(cell.y) * 0.5
		px_min = minf(px_min, plane_x)
		px_max = maxf(px_max, plane_x)
		pz_min = minf(pz_min, float(cell.y) * ROW)
		pz_max = maxf(pz_max, float(cell.y) * ROW)
		var stand: float = TILE.stand_height(tile)
		_stand[i] = stand
		_vis[i] = stand
		_tiles[i] = tile
		var flags := F_EXISTS
		var object_id := String(tile.object_type_id)
		var surface := String(tile.surface_type)
		if bool(tile.walkable):
			flags |= F_WALK
		else:
			flags |= F_UNWALK
		if surface == "road" or object_id == "glut_bridge_deck" or object_id == "frontier_scene_solid" or flat_cells.has(cell):
			flags |= F_FLAT
		# Paket A4: Massiv und Oberseite setzt _apply_layout (massif_layout.gd) nach dieser Schleife.
		max_level = maxf(max_level, _vis[i])
		# Paket L3: Gebaeude- und Padfelder (ohne Strassen und Bruecken) bekommen im Shader einen Staubrand.
		if object_id == "frontier_scene_solid" or (flat_cells.has(cell) and surface != "road" and object_id != "glut_bridge_deck"):
			flags |= F_PAD
		if surface == "sand":
			flags |= F_SAND
		_flags[i] = flags
		if bool(tile.explicit_hex_ramps):
			_explicit[i] = 1
			if int(tile.ramp_direction) >= 0:
				_ramp[i] = int(tile.ramp_direction) if TILE.is_explicit_ramp(tile) else RAMP_BAD
	if not tiles.is_empty():
		plane_rect = Rect2(px_min, pz_min, px_max - px_min, pz_max - pz_min)
	bake_parts = {"tiles_msec": float(Time.get_ticks_usec() - started) / 1000.0}
	var part_t := Time.get_ticks_usec()
	_apply_layout(LAYOUT.compute(tiles, flat_cells))
	bake_parts["layout_msec"] = float(Time.get_ticks_usec() - part_t) / 1000.0
	part_t = Time.get_ticks_usec()
	if ext_on:
		_fill_ext_stand()
	_fill_apron()
	bake_parts["ext_apron_msec"] = float(Time.get_ticks_usec() - part_t) / 1000.0
	part_t = Time.get_ticks_usec()
	wall_edge_count = 0
	height_edge_count = 0
	# Jede Kante einmal (Richtungen 0, 1, 5), Bits auf beiden Seiten setzen.
	# Ladezeit 29.11.: Richtungsliste und Versaetze einmal vorab (gleiche Reihenfolge wie vorher).
	var dir_order := PackedInt32Array([0, 1, 5, 2, 3, 4])
	var dir_q := PackedInt32Array()
	var dir_r := PackedInt32Array()
	for d in range(6):
		dir_q.append(HEX.DIRECTIONS[d].x)
		dir_r.append(HEX.DIRECTIONS[d].y)
	for r in range(_h):
		for q in range(_w):
			var i := r * _w + q
			if _flags[i] & F_EXISTS == 0:
				continue
			for d in dir_order:
				var nq: int = q + dir_q[d]
				var nr: int = r + dir_r[d]
				var j := -1
				if nq >= 0 and nr >= 0 and nq < _w and nr < _h:
					j = nr * _w + nq
				var exists_j := j >= 0 and (_flags[j] & F_EXISTS) != 0
				if ext_on and not exists_j:
					continue # Paket L4: am Kartenrand laeuft das Gelaende weiter (Ring), keine Wand ins Leere
				if exists_j and d >= 2 and d <= 4:
					continue # vom Nachbarn aus schon gesetzt
				var s_i := _stand[i]
				var s_j := _stand[j] if exists_j else 0.0
				var bit: int = 1 << int(d)
				var back: int = 1 << ((int(d) + 3) % 6)
				var halde_edge := exists_j and _halde_edge(i, j)
				if halde_edge:
					_vsoft[i] |= bit
					_vsoft[j] |= back
				if is_equal_approx(s_i, s_j):
					# Paket A2: gleiche Stufe, aber Massiv hoeher gezeichnet: im Bild "Fels" eine Wand (nur Darstellung),
					# an der Halde ein weicher Hang.
					if exists_j and not is_equal_approx(_vis[i], _vis[j]):
						_fhdiff[i] |= bit
						_fhdiff[j] |= back
						if not halde_edge:
							_vwall[i] |= bit
							_vwall[j] |= back
					continue
				# Paket A4: Wandkrone (Daten T - 1, gezeichnet T) und Randfeld/Kern liegen gezeichnet gleich hoch: keine Kante.
				if exists_j and (_flags[i] & (F_MASSIF | F_MASSIF_TOP)) != 0 and (_flags[j] & (F_MASSIF | F_MASSIF_TOP)) != 0 \
						and is_equal_approx(_vis[i], _vis[j]):
					continue
				var passable := exists_j and _passable(i, j, d)
				_hdiff[i] |= bit
				# Rampen-Halbschritt (Stufenunterschied 0,5), gesperrt = Seitenkante eines Rampenfeldes: nicht ins Bild "Fels".
				var soft := exists_j and not passable and absf(s_i - s_j) < 0.75
				if not soft:
					_fhdiff[i] |= bit
				height_edge_count += 1
				if not passable:
					_wall[i] |= bit
					wall_edge_count += 1
				if exists_j:
					_hdiff[j] |= back
					if not soft:
						_fhdiff[j] |= back
					if not passable:
						_wall[j] |= back
	bake_parts["edges_msec"] = float(Time.get_ticks_usec() - part_t) / 1000.0
	bake_msec = float(Time.get_ticks_usec() - started) / 1000.0


## Paket L4: Felder ohne Karte (Randstreifen der Tabellen) bekommen die Standhoehe des naechsten Kartenfeldes
## (Mehrquellen-Breitensuche ueber die sechs Nachbarn). Deterministisch: Reihenfolge = Feldindex, Richtungen 0..5.
func _fill_ext_stand() -> void:
	var count := _w * _h
	_stand_ext = PackedFloat32Array()
	_stand_ext.resize(count)
	var queue := PackedInt32Array()
	var done := PackedByteArray()
	done.resize(count)
	for i in count:
		if (_flags[i] & F_EXISTS) != 0:
			_stand_ext[i] = _vis[i]
			done[i] = 1
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		var q := i % _w
		var r := i / _w
		for d in range(6):
			var dir: Vector2i = HEX.DIRECTIONS[d]
			var nq: int = q + dir.x
			var nr: int = r + dir.y
			if nq < 0 or nr < 0 or nq >= _w or nr >= _h:
				continue
			var j := nr * _w + nq
			if done[j] == 1:
				continue
			done[j] = 1
			_stand_ext[j] = _stand_ext[i]
			queue.append(j)


## Paket A4: Massive und Oberseiten aus der Einteilung (massif_layout.gd) in die Tabellen schreiben. Ring 1/2 = Halde (Hoehe aus den
## Kartendaten), Ring 3 und Kern = Massiv, auf die Oberseitenstufe T gezeichnet (Wandkrone buendig); Randfeld/Oberseite = F_MASSIF_TOP;
## Landeflaeche = F_LAND.
func _apply_layout(layout) -> void:
	_layout = layout
	for cell: Vector2i in layout.cells:
		var i := _index(cell.x, cell.y)
		if i < 0:
			continue
		var kind: int = layout.kind_at(cell)
		if kind >= LAYOUT.K_EDGE:
			_flags[i] |= F_MASSIF_TOP
		else:
			_flags[i] |= F_MASSIF
			if kind <= LAYOUT.K_HALDE_IN:
				_halde[i] = kind
				_vis[i] = snappedf(_stand[i] * MASSIF_SCALE, 0.25)   # Raster 0,25 wie die Stufenliste je Ladestueck
			elif kind == LAYOUT.K_CROWN:
				# Wandkrone: gezeichnet buendig auf der Stufe der Terrasse (Taschennachbar), nicht auf T - 1 der Daten.
				_vis[i] = snappedf(layout.flush_level_at(cell) * MASSIF_SCALE, 0.25)
				_flags[i] |= F_CROWN
			else:
				_vis[i] = snappedf(_stand[i] * MASSIF_SCALE, 0.25)
		if layout.land_at(cell) != 0:
			_flags[i] |= F_LAND
		max_level = maxf(max_level, _vis[i])
	# Die Landeflaeche fuer die Darstellung zwei Felder weiter (nur Taschenfelder), damit am Rand des Rumpfes die
	# Plattenversatz-Grenze 0,05 noch voll gilt (weicher Anteil des groben Flaggenbildes).
	var frontier: Array[Vector2i] = []
	for cell: Vector2i in layout.cells:
		if layout.land_at(cell) != 0:
			frontier.append(cell)
	for margin_step in range(2):
		var next: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			for d in range(6):
				var n: Vector2i = cell + HEX.DIRECTIONS[d]
				var ni := _index(n.x, n.y)
				if ni < 0 or (_flags[ni] & F_MASSIF_TOP) == 0 or (_flags[ni] & F_LAND) != 0:
					continue
				_flags[ni] |= F_LAND
				next.append(n)
		frontier = next


## Einteilung der Massive (massif_layout.gd) dieser Karte.
func massif_layout():
	return _layout


## Schuttfuss-Wert des Feldes (APRON_RINGS, Halde = 1). Fuer das Geroell am Auslauf.
func apron_of(cell: Vector2i) -> float:
	var i := _index(cell.x, cell.y)
	return _apr[i] if i >= 0 else 0.0


## Haldenring des Feldes (1 = aussen, 0 = kein Ring/kein Massiv). Fuer Pruefer.
func halde_ring(cell: Vector2i) -> int:
	var i := _index(cell.x, cell.y)
	return int(_halde[i]) if i >= 0 else 0


## Kante zwischen i und j gehoert zur Halde (Boden-Halde oder Halde-Halde): im Bild "Fels" weich.
func _halde_edge(i: int, j: int) -> bool:
	var hi: bool = _halde[i] != 0
	var hj: bool = j >= 0 and _halde[j] != 0
	var mi: bool = (_flags[i] & F_MASSIF) != 0
	var mj: bool = j >= 0 and (_flags[j] & F_MASSIF) != 0
	if hi and hj:
		return true
	if hi and not mj:
		return true
	if hj and not mi:
		return true
	return false


## Paket A2: Schuttfuss je Feld = APRON_RINGS[Abstand zum naechsten Massivfeld] (Breitensuche, hoechstens 3 Ringe).
func _fill_apron() -> void:
	var count := _w * _h
	_apr = PackedFloat32Array()
	_apr.resize(count)
	var dist := PackedByteArray()
	dist.resize(count)
	dist.fill(255)
	var queue := PackedInt32Array()
	for i in count:
		if (_flags[i] & F_MASSIF) != 0:
			dist[i] = 0
			queue.append(i)
	var head := 0
	var last := APRON_RINGS.size() - 1
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		_apr[i] = float(APRON_RINGS[dist[i]])
		if dist[i] >= last:
			continue
		var q := i % _w
		var r := i / _w
		for d in range(6):
			var dir: Vector2i = HEX.DIRECTIONS[d]
			var nq: int = q + dir.x
			var nr: int = r + dir.y
			if nq < 0 or nr < 0 or nq >= _w or nr >= _h:
				continue
			var j := nr * _w + nq
			if dist[j] != 255:
				continue
			dist[j] = dist[i] + 1
			queue.append(j)
	# Runde 3: die Haldenringe selbst sind Schuttfuss.
	for i in count:
		if _halde[i] != 0:
			_apr[i] = 1.0


## Paket A2: Nachbarfeld in Richtung d ist ein Massivfeld (fuer das Geroell am Fuss).
func is_massif_edge(cell: Vector2i, d: int) -> bool:
	var dir: Vector2i = HEX.DIRECTIONS[d]
	var j := _index(cell.x + dir.x, cell.y + dir.y)
	return j >= 0 and (_flags[j] & F_MASSIF) != 0


## Stufe des Feldes; ohne Karte (Kulisse an) die des naechsten Kartenfeldes, ausserhalb der Tabellen die des naechsten Tabellenrandes.
func stand_ext_of(cell: Vector2i) -> float:
	if not ext_on:
		var j := _index(cell.x, cell.y)
		return _stand[j] if j >= 0 and (_flags[j] & F_EXISTS) != 0 else 0.0
	var qq := clampi(cell.x - _q_min, 0, _w - 1)
	var rr := clampi(cell.y - _r_min, 0, _h - 1)
	return _stand_ext[rr * _w + qq]


## Anzahl Kartenfelder im Ladestueck (0 = reines Ringstueck, CHUNK * CHUNK = ganz von der Karte gedeckt).
func chunk_cell_count(chunk: Vector2i) -> int:
	var n := 0
	for r in range(chunk.y * CHUNK, chunk.y * CHUNK + CHUNK):
		for q in range(chunk.x * CHUNK, chunk.x * CHUNK + CHUNK):
			var i := _index(q, r)
			if i >= 0 and (_flags[i] & F_EXISTS) != 0:
				n += 1
	return n


func _endpoint(i: int, d: int) -> float:
	if _flags[i] & F_WALK == 0:
		return INF
	var rd: int = _ramp[i]
	if rd == RAMP_NONE:
		return _stand[i]
	if rd == RAMP_BAD:
		return INF
	if d == rd:
		return _stand[i] + 0.5
	if d == (rd + 3) % 6:
		return _stand[i] - 0.5
	return _stand[i]


## Gleich wie TILE._allows_step ohne Registry (rohe walkable-Werte der Karte).
func _passable(i: int, j: int, d: int) -> bool:
	var ei := _explicit[i] == 1
	var ej := _explicit[j] == 1
	if ei and ej:
		var a := _endpoint(i, d)
		var b := _endpoint(j, (d + 3) % 6)
		return is_finite(a) and is_finite(b) and is_equal_approx(a, b)
	if ei or ej:
		return false
	return TILE.allows_step(_tiles[i], _tiles[j])


## Fuer Pruefer: begehbar laut eigener Kantenrechnung (zum Abgleich mit TILE.allows_step).
func edge_passable(cell: Vector2i, d: int) -> bool:
	var i := _index(cell.x, cell.y)
	var dir: Vector2i = HEX.DIRECTIONS[d]
	var j := _index(cell.x + dir.x, cell.y + dir.y)
	if i < 0 or j < 0 or _flags[i] & F_EXISTS == 0 or _flags[j] & F_EXISTS == 0:
		return false
	return _passable(i, j, d)


func is_wall_edge(cell: Vector2i, d: int) -> bool:
	var i := _index(cell.x, cell.y)
	return i >= 0 and (_wall[i] & (1 << d)) != 0


## Gezeichnete Stufe am Tabellenindex: Kartenfeld = seine Stufe (Massiv: hoeher, Paket A2); sonst (Kulisse an) die des
## naechsten Kartenfeldes, sonst 0.
func _stand_at(i: int) -> float:
	if i < 0:
		return 0.0
	if (_flags[i] & F_EXISTS) != 0:
		return _vis[i]
	return _stand_ext[i] if ext_on else 0.0


func _index(q: int, r: int) -> int:
	var qq := q - _q_min
	var rr := r - _r_min
	if qq < 0 or rr < 0 or qq >= _w or rr >= _h:
		return -1
	return rr * _w + qq


func tile_exists(cell: Vector2i) -> bool:
	var i := _index(cell.x, cell.y)
	return i >= 0 and (_flags[i] & F_EXISTS) != 0


func stand_height_of(cell: Vector2i) -> float:
	var i := _index(cell.x, cell.y)
	return _stand[i] * height_step if i >= 0 else 0.0


## Paket L3: Bild der gesperrten Kanten fuer den Bodenshader. Ein Texel je Feld (Breite/Hoehe wie die interne Tabelle,
## Ursprung = (q_min, r_min)); Bit d gesetzt = Kante d dieses Feldes ist gesperrt UND das Nachbarfeld liegt hoeher
## (dieses Feld steht also am Wandfuss). Format R8, das Bitmuster wird im Shader als Ganzzahl gelesen.
func foot_edge_image() -> Image:
	var data := PackedByteArray()
	data.resize(_w * _h * 2)
	for r in range(_h):
		for q in range(_w):
			var i := r * _w + q
			if (_flags[i] & F_PAD) != 0:
				data[i * 2 + 1] = 255
			var wall: int = _wall[i]
			if wall == 0 or (_flags[i] & F_EXISTS) == 0:
				continue
			var bits := 0
			for d in 6:
				if (wall & (1 << d)) == 0:
					continue
				var dir: Vector2i = HEX.DIRECTIONS[d]
				var nq: int = q + dir.x
				var nr: int = r + dir.y
				if nq < 0 or nr < 0 or nq >= _w or nr >= _h:
					continue
				var j := nr * _w + nq
				if (_flags[j] & F_EXISTS) != 0 and _stand[j] > _stand[i]:
					bits |= 1 << d
			data[i * 2] = bits
	return Image.create_from_data(_w, _h, false, Image.FORMAT_RG8, data)


func foot_edge_origin() -> Vector2i:
	return Vector2i(_q_min, _r_min)


func is_walkable(cell: Vector2i) -> bool:
	var i := _index(cell.x, cell.y)
	return i >= 0 and (_flags[i] & F_WALK) != 0


static func _ensure_tables() -> void:
	if not _cell_tables.is_empty():
		return
	_dir_plane = []
	for d in range(6):
		_dir_plane.append(HEX.axial_to_plane(Vector2(HEX.DIRECTIONS[d])).normalized())
	# Grobe Zelle = 4 x 4 feine Punkte. Zwei Zellarten (gerade/ungerade Zellreihe im Block aus zwei Hexreihen).
	# Je Art: Liste der beruehrten Felder mit Anzahl Punkte, und (Feld, naechste Kante) mit Anzahl.
	for kind in range(2):
		var tiles := {}
		var edges := {}
		for px in range(4):
			for pz in range(kind * 4, kind * 4 + 4):
				var rel := Vector2((float(px) + 0.5) * DX, (float(pz) + 0.5) * DZ)
				var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(rel))
				var offset: Vector2 = rel - HEX.axial_to_plane(Vector2(cell))
				var best := 0
				var best_dot := -INF
				for d in range(6):
					var dot: float = offset.dot(_dir_plane[d])
					if dot > best_dot:
						best_dot = dot
						best = d
				tiles[cell] = int(tiles.get(cell, 0)) + 1
				var key := Vector3i(cell.x, cell.y, best)
				edges[key] = int(edges.get(key, 0)) + 1
		var tile_list: Array = []
		var keys: Array = tiles.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
		for cell: Vector2i in keys:
			tile_list.append([cell.x, cell.y, float(tiles[cell]) / 16.0])
		var edge_list: Array = []
		var ekeys: Array = edges.keys()
		ekeys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.x < b.x or (a.x == b.x and (a.y < b.y or (a.y == b.y and a.z < b.z))))
		for key: Vector3i in ekeys:
			edge_list.append([key.x, key.y, key.z, float(edges[key]) / 16.0])
		_cell_tables.append({"tiles": tile_list, "edges": edge_list})


# ---------------------------------------------------------------- Ladestueck-Raster

static func chunk_of_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / float(CHUNK)), floori(float(cell.y) / float(CHUNK)))


func chunk_of_plane(x: float, z: float) -> Vector2i:
	return chunk_of_cell(HEX.round_axial(HEX.plane_to_axial(Vector2(x, z))))


## Ladezeit 29.11.: darf aus Hintergrundfaeden gerufen werden (Netzbau im WorkerThreadPool). Das Raster wird ausserhalb der Sperre
## gebaut (reine Rechnung aus den festen Tabellen); bauen zwei Faeden dasselbe Stueck, gewinnt das erste, beide sind gleich.
func region(chunk: Vector2i) -> Region:
	_region_mutex.lock()
	var cached = _regions.get(chunk)
	if cached != null:
		_region_tick += 1
		_region_used[chunk] = _region_tick
	_region_mutex.unlock()
	if cached != null:
		return cached
	var started := Time.get_ticks_usec()
	var rg := _build_region(chunk)
	var used := Time.get_ticks_usec() - started
	_region_mutex.lock()
	var other = _regions.get(chunk)
	if other != null:
		_region_mutex.unlock()
		return other
	region_build_usec += used
	region_build_count += 1
	_regions[chunk] = rg
	_region_tick += 1
	_region_used[chunk] = _region_tick
	if _regions.size() > REGION_CACHE:
		# Nur beim Neubau (ohnehin teuer): die am laengsten nicht genutzte Region suchen (REGION_CACHE Eintraege).
		var oldest = null
		var oldest_tick := _region_tick + 1
		for key: Vector2i in _region_used:
			var last_use: int = _region_used[key]
			if last_use < oldest_tick:
				oldest_tick = last_use
				oldest = key
		_regions.erase(oldest)
		_region_used.erase(oldest)
	_region_mutex.unlock()
	return rg


## Stueck samt Rand ganz auf einer Hoehe (fuer die Uebersicht: dann 1 Punkt je Feld reicht).
func chunk_is_flat(chunk: Vector2i) -> bool:
	var first := NAN
	for r in range(chunk.y * CHUNK - 1, chunk.y * CHUNK + CHUNK + 1):
		for q in range(chunk.x * CHUNK - 1, chunk.x * CHUNK + CHUNK + 1):
			var i := _index(q, r)
			var s := _stand_at(i)
			if is_nan(first):
				first = s
			elif not is_equal_approx(first, s):
				return false
	return true


## Ladezeit 29.11.: gemeinsame Tabellen im Hauptfaden anlegen, bevor Hintergrundfaeden rechnen (danach nur noch Lesen).
func prepare_threads() -> void:
	_ensure_tables()
	_ensure_overview_tables()


func clear_regions() -> void:
	_region_mutex.lock()
	_regions.clear()
	_region_used.clear()
	_region_mutex.unlock()


func _build_region(chunk: Vector2i) -> Region:
	var rg := Region.new()
	rg.chunk = chunk
	var q0 := float(chunk.x * CHUNK) - 0.5 - REGION_MARGIN
	var q1 := float(chunk.x * CHUNK + CHUNK) - 0.5 + REGION_MARGIN
	var r0 := float(chunk.y * CHUNK) - 0.5 - REGION_MARGIN
	var r1 := float(chunk.y * CHUNK + CHUNK) - 0.5 + REGION_MARGIN
	var xmin := q0 + r0 * 0.5
	var xmax := q1 + r1 * 0.5
	var zmin := r0 * ROW
	var zmax := r1 * ROW
	rg.ix0 = floori(xmin / DX - 0.5) - 1
	rg.iz0 = floori(zmin / DZ - 0.5) - 1
	var ix1 := ceili(xmax / DX - 0.5) + 1
	var iz1 := ceili(zmax / DZ - 0.5) + 1
	rg.nx = ix1 - rg.ix0 + 1
	rg.nz = iz1 - rg.iz0 + 1
	# Grobe Zellen fuer Catmull-Rom: Zelle floor(u)-1 .. floor(u)+2 mit u = (i + 0.5) / 4 - 0.5.
	rg.cx0 = floori((float(rg.ix0) + 0.5) / 4.0 - 0.5) - 1
	rg.cz0 = floori((float(rg.iz0) + 0.5) / 4.0 - 0.5) - 1
	var cx1 := floori((float(ix1) + 0.5) / 4.0 - 0.5) + 2
	var cz1 := floori((float(iz1) + 0.5) / 4.0 - 0.5) + 2
	rg.ncx = cx1 - rg.cx0 + 1
	rg.ncz = cz1 - rg.cz0 + 1
	var cells := rg.ncx * rg.ncz
	# Je grobe Zelle: beruehrte Felder (Index, Anteil).
	var cell_tile_idx := PackedInt32Array()
	var cell_tile_w := PackedFloat32Array()
	var cell_start := PackedInt32Array()
	cell_start.resize(cells + 1)
	var edge_idx := PackedInt32Array()
	var edge_dir := PackedInt32Array()
	var edge_w := PackedFloat32Array()
	var edge_start := PackedInt32Array()
	edge_start.resize(cells + 1)
	var levels := {}
	var any_flat := false
	var any_sand := false
	var any_unwalk := false
	var any_massif := false
	var any_top := false
	var any_land := false
	var any_apron := false
	var any_hdiff := false
	for cz in range(rg.cz0, cz1 + 1):
		var kind := cz & 1
		var bz := cz >> 1
		var table: Dictionary = _cell_tables[kind]
		for cx in range(rg.cx0, cx1 + 1):
			var c := (cz - rg.cz0) * rg.ncx + (cx - rg.cx0)
			cell_start[c] = cell_tile_idx.size()
			edge_start[c] = edge_idx.size()
			var bq := cx - bz
			var br := 2 * bz
			for entry: Array in table["tiles"]:
				var i := _index(bq + int(entry[0]), br + int(entry[1]))
				cell_tile_idx.append(i)
				cell_tile_w.append(float(entry[2]))
				var s := _stand_at(i)
				if i >= 0 and (_flags[i] & F_EXISTS) != 0:
					var fl: int = _flags[i]
					any_flat = any_flat or (fl & F_FLAT) != 0
					any_sand = any_sand or (fl & F_SAND) != 0
					any_unwalk = any_unwalk or (fl & F_UNWALK) != 0
					any_massif = any_massif or (fl & F_MASSIF) != 0
					any_top = any_top or (fl & F_MASSIF_TOP) != 0
					any_land = any_land or (fl & F_LAND) != 0
					any_apron = any_apron or _apr[i] > 0.0
				levels[snappedf(s, 0.25)] = true
			for entry: Array in table["edges"]:
				var i := _index(bq + int(entry[0]), br + int(entry[1]))
				if i < 0 or (_fhdiff[i] & (1 << int(entry[2]))) == 0:
					continue
				any_hdiff = true
				edge_idx.append(i)
				edge_dir.append(int(entry[2]))
				edge_w.append(float(entry[3]))
	cell_start[cells] = cell_tile_idx.size()
	edge_start[cells] = edge_idx.size()
	var sorted: Array = levels.keys()
	sorted.sort()
	rg.base = float(sorted[0])
	rg.step_count = sorted.size() - 1
	rg.step_size.resize(rg.step_count)
	rg.step_low.resize(rg.step_count)
	var coarse_steps: Array = []
	for k in rg.step_count:
		rg.step_size[k] = float(sorted[k + 1]) - float(sorted[k])
		rg.step_low[k] = float(sorted[k])
		var thr := float(sorted[k + 1]) - 0.01
		var field := PackedFloat32Array()
		field.resize(cells)
		for c in cells:
			var v := 0.0
			for e in range(cell_start[c], cell_start[c + 1]):
				var i: int = cell_tile_idx[e]
				var s := _stand_at(i)
				if s >= thr:
					v += cell_tile_w[e]
			field[c] = v
		coarse_steps.append(field)
	rg.has_flat = any_flat
	rg.has_sand = any_sand
	rg.has_unwalk = any_unwalk
	rg.c_flat = _coarse_flag(rg, cells, cell_start, cell_tile_idx, cell_tile_w, F_FLAT) if any_flat else PackedFloat32Array()
	rg.c_sand = _coarse_flag(rg, cells, cell_start, cell_tile_idx, cell_tile_w, F_SAND) if any_sand else PackedFloat32Array()
	rg.c_unwalk = _coarse_flag(rg, cells, cell_start, cell_tile_idx, cell_tile_w, F_UNWALK) if any_unwalk else PackedFloat32Array()
	rg.has_massif = any_massif
	rg.c_massif = _coarse_flag(rg, cells, cell_start, cell_tile_idx, cell_tile_w, F_MASSIF) if any_massif else PackedFloat32Array()
	rg.has_top = any_top
	rg.c_top = _coarse_flag(rg, cells, cell_start, cell_tile_idx, cell_tile_w, F_MASSIF_TOP) if any_top else PackedFloat32Array()
	rg.has_land = any_land
	rg.c_land = _coarse_flag(rg, cells, cell_start, cell_tile_idx, cell_tile_w, F_LAND) if any_land else PackedFloat32Array()
	rg.has_apron = any_apron
	if any_apron:
		rg.c_apron.resize(cells)
		for c in cells:
			var v := 0.0
			for e in range(cell_start[c], cell_start[c + 1]):
				var i: int = cell_tile_idx[e]
				if i >= 0:
					v += cell_tile_w[e] * _apr[i]
			rg.c_apron[c] = v
	if rg.step_count > 0:
		var num := PackedFloat32Array()
		num.resize(cells)
		var wgt := PackedFloat32Array()
		wgt.resize(cells)
		for c in cells:
			var a := 0.0
			var b := 0.0
			for e in range(edge_start[c], edge_start[c + 1]):
				var w: float = edge_w[e]
				b += w
				var ei: int = edge_idx[e]
				if ((_wall[ei] | _vwall[ei]) & ~_vsoft[ei] & (1 << edge_dir[e])) != 0:
					a += w
			num[c] = a
			wgt[c] = b
		for field in coarse_steps:
			rg.f_steps.append(_upsample(rg, field))
		rg.f_num = _upsample(rg, num)
		rg.f_wgt = _upsample(rg, wgt)
	# Wand im Stueck selbst (fuer die Aufloesung "nah")?
	for r in range(chunk.y * CHUNK - 1, chunk.y * CHUNK + CHUNK + 1):
		for q in range(chunk.x * CHUNK - 1, chunk.x * CHUNK + CHUNK + 1):
			var i := _index(q, r)
			if i >= 0 and (_wall[i] | _vwall[i]) != 0:
				rg.has_wall = true
				break
		if rg.has_wall:
			break
	return rg


func _coarse_flag(rg: Region, cells: int, cell_start: PackedInt32Array, idx: PackedInt32Array, wts: PackedFloat32Array, flag: int) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize(cells)
	for c in cells:
		var v := 0.0
		for e in range(cell_start[c], cell_start[c + 1]):
			var i: int = idx[e]
			if i >= 0 and (_flags[i] & flag) != 0:
				v += wts[e]
		field[c] = v
	return field


static func _cr_weights(t: float) -> PackedFloat32Array:
	var t2 := t * t
	var t3 := t2 * t
	return PackedFloat32Array([(-t3 + 2.0 * t2 - t) * 0.5, (3.0 * t3 - 5.0 * t2 + 2.0) * 0.5,
		(-3.0 * t3 + 4.0 * t2 + t) * 0.5, (t3 - t2) * 0.5])


## Catmull-Rom von groben Zellen (1 Feld x 1 Hexreihe) auf das feine Raster (4 x 4 je Zelle), getrennt in x und z.
## Feiner Punkt i liegt bei Zellkoordinate u = (i + 0.5) / 4 - 0.5; Gewichte haengen nur von i mod 4 ab.
func _upsample(rg: Region, coarse: PackedFloat32Array) -> PackedFloat32Array:
	var weights: Array = [_cr_weights(0.625), _cr_weights(0.875), _cr_weights(0.125), _cr_weights(0.375)]
	var tmp := PackedFloat32Array()
	tmp.resize(rg.ncz * rg.nx)
	for i in rg.nx:
		var gi := rg.ix0 + i
		var m := posmod(gi, 4)
		var first := floori((float(gi) + 0.5) / 4.0 - 0.5) - 1 - rg.cx0
		var w: PackedFloat32Array = weights[m]
		var w0 := w[0]
		var w1 := w[1]
		var w2 := w[2]
		var w3 := w[3]
		for cz in rg.ncz:
			var row := cz * rg.ncx + first
			tmp[cz * rg.nx + i] = coarse[row] * w0 + coarse[row + 1] * w1 + coarse[row + 2] * w2 + coarse[row + 3] * w3
	var out := PackedFloat32Array()
	out.resize(rg.nz * rg.nx)
	for j in rg.nz:
		var gj := rg.iz0 + j
		var m := posmod(gj, 4)
		var first := floori((float(gj) + 0.5) / 4.0 - 0.5) - 1 - rg.cz0
		var w: PackedFloat32Array = weights[m]
		var w0 := w[0]
		var w1 := w[1]
		var w2 := w[2]
		var w3 := w[3]
		var a0 := first * rg.nx
		var a1 := a0 + rg.nx
		var a2 := a1 + rg.nx
		var a3 := a2 + rg.nx
		var o := j * rg.nx
		for i in rg.nx:
			out[o + i] = tmp[a0 + i] * w0 + tmp[a1 + i] * w1 + tmp[a2 + i] * w2 + tmp[a3 + i] * w3
	return out


# ---------------------------------------------------------------- Hoehenfunktion

## Wertet die Landschaft in Ebenen-Koordinaten (Felder) aus, mit dem Raster eines Ladestuecks.
## out (Groesse 7): [hoehe Welteinheiten, fels 0..1, schuttfuss 0..1, eben 0..1, hoehe normiert 0..1,
## fusshoehe Welteinheiten, wand 0/1]. micro = false laesst das Kleinrelief weg (Uebersicht).
func eval_in(rg: Region, x: float, z: float, out: PackedFloat32Array, micro: bool = true) -> void:
	var n := rg.step_count
	var eb := rg.coarse(rg.c_flat, x, z) if rg.has_flat else 0.0
	var fw := 0.0
	if n > 0:
		fw = smoothstep(0.3, 0.7, rg.fels(x, z))
	var amp := (1.0 - eb) * lerpf(WARP_OPEN, WARP_WALL, fw)
	var wx := x
	var wz := z
	if amp > 0.0005 and n > 0:
		wx += amp * _noise.get_noise_2d(x * 1.3 + 101.7, z * 1.3 - 33.1)
		wz += amp * _noise.get_noise_2d(x * 1.3 - 57.3, z * 1.3 + 88.9)
	# Paket A2: Anteil Massiv am Punkt (weich, aus dem groben Flaggenbild).
	var mz := 0.0
	if rg.has_massif:
		mz = smoothstep(0.02, 0.25, rg.coarse(rg.c_massif, x, z))
	if mz > 0.0 and n > 0:
		# Runde 7: grosser, langsamer Versatz -> runder, wulstiger Umriss mit wenigen grossen Vorspruengen.
		wx += mz * MASSIF_WARP * _noise.get_noise_2d(x * MASSIF_WARP_FREQ + 41.0, z * MASSIF_WARP_FREQ - 7.0)
		wz += mz * MASSIF_WARP * _noise.get_noise_2d(x * MASSIF_WARP_FREQ - 13.0, z * MASSIF_WARP_FREQ + 29.0)
	var h_lv := rg.base
	var talus := 0.0
	var foot := rg.base
	var foot_w := 0.0
	var fw2 := 0.0
	if n > 0:
		# Fels am unverschobenen Punkt reicht (spart eine zweite Abfrage; Fels ist weich und aendert sich langsam).
		fw2 = fw
		var gully := 0.0
		var rill := 1.0
		if fw2 > 0.0:
			gully = GULLY * _noise.get_noise_2d(wx * 3.1 + 7.7, wz * 3.1 + 1.3)
			rill = 0.7 + 0.6 * (0.5 + 0.5 * _noise.get_noise_2d(wx * 4.3 - 5.1, wz * 4.3 + 9.4))
			if mz > 0.0:
				# Runde 3: feine senkrechte Rillen ("Vorhang") am Massiv weitgehend weg, die Bloecke bleiben.
				gully *= 1.0 - MASSIF_GULLY_CUT * mz
				rill = lerpf(rill, 1.0, MASSIF_GULLY_CUT * mz)
				# Gebrochene Kante: je Zelle ein fester Versatz (eckige Bloecke), an Zellgrenzen eine Kerbe.
				var brk := _cell_value.get_noise_2d(wx, wz)
				var edge_gap := _cell_edge.get_noise_2d(wx, wz) + 1.0
				var notch := 1.0 - smoothstep(0.0, NOTCH_WIDTH, edge_gap)
				gully += mz * (BREAK_AMP * brk - NOTCH_AMP * notch)
		# Wandhoehe = Summe der Stufen, die hier gerade uebergehen. Haengt nur von den Werten am Punkt ab, nicht davon,
		# wie ein Ladestueck seine Stufen aufteilt (sonst Naehte an Stueckgrenzen).
		var bs := PackedFloat32Array()
		bs.resize(n)
		var active := 0.0
		for k in n:
			var field: PackedFloat32Array = rg.f_steps[k]
			var bk := rg.fine(field, wx, wz)
			if mz > 0.0:
				# Runde 7: am Massiv staerker geglaettet (5 Punkte) - keine Sechseck-Zacken/Rippen.
				var r := MASSIF_BLUR * mz
				var blur := (bk + rg.fine(field, wx + r, wz) + rg.fine(field, wx - r, wz) + rg.fine(field, wx, wz + r) + rg.fine(field, wx, wz - r)) / 5.0
				bk = blur
			bk = clampf(bk, 0.0, 1.0)
			bs[k] = bk
			active += rg.step_size[k] * smoothstep(0.0, 0.06, bk) * (1.0 - smoothstep(0.86, 0.98, bk))
		var delta := maxf(active * height_step, 0.01)
		var tal := minf(clampf(delta * TALUS_SHARE, TALUS_MIN, lerpf(TALUS_MAX, MASSIF_TALUS_MAX, mz)) * rill, delta * 0.45)
		var ww := clampf((delta - tal) / WALL_TAN, WALL_MIN_WIDTH, lerpf(WALL_MAX_WIDTH, MASSIF_WALL_MAX, mz))
		var x_wb := WALL_TOP - ww
		var x_te := x_wb - lerpf(TALUS_WIDTH, MASSIF_TALUS_WIDTH, mz)
		var tw_used := x_wb - x_te
		for k in n:
			var b := bs[k]
			var size: float = rg.step_size[k]
			var g := b
			if fw2 > 0.0 and b > 0.0 and b < 1.0:
				var d := (b - 0.5) * 0.95 + gully
				var gw := 0.0
				if d >= WALL_TOP:
					gw = 1.0
				elif d >= x_wb:
					var lin := (d - x_wb) / ww
					if mz > 0.0:
						lin = lerpf(lin, _terrace(lin), mz)
					gw = (tal + (delta - tal) * lin) / delta
				elif d > x_te:
					gw = tal / delta * pow((d - x_te) / tw_used, 1.7)
				g = b + (gw - b) * fw2
				var zone := smoothstep(x_te, x_te + 0.08, d) * (1.0 - smoothstep(x_wb - 0.02, x_wb + 0.05, d))
				talus = maxf(talus, zone * fw2)
				# Fusshoehe = untere Stufe der untersten Stufe, die hier uebergeht (unabhaengig von der Aufteilung).
				if foot_w <= 0.0 and b > 0.06 and b < 0.86:
					foot_w = fw2
					foot = rg.step_low[k]
			h_lv += size * g
	var h := h_lv * height_step
	var flat_k := 1.0 - eb
	if micro and flat_k > 0.0:
		var relief := BUMP * _noise.get_noise_2d(x * 2.2 + 3.3, z * 2.2 + 4.4)
		# Paket A4: Oberseite (begehbar, F_MASSIF_TOP) und Landeflaeche (F_LAND) als weiche Anteile aus den groben Flaggenbildern.
		var tz := 0.0
		var lz := 0.0
		if rg.has_top:
			tz = smoothstep(0.02, 0.25, rg.coarse(rg.c_top, x, z))
			if rg.has_land:
				lz = smoothstep(0.05, 0.6, rg.coarse(rg.c_land, x, z))
		var land_k := lerpf(1.0, LAND_RELIEF, lz)
		relief *= land_k
		if rg.has_sand:
			var sand := rg.coarse(rg.c_sand, x, z)
			if sand > 0.01:
				var phase := (x * 0.8 + z * 0.6) * 9.0 + 3.0 * _noise.get_noise_2d(x * 0.35 + 12.0, z * 0.35 - 4.0)
				relief += DUNE * sand * sin(phase)
		var unwalk := 0.0
		if rg.has_unwalk:
			unwalk = rg.coarse(rg.c_unwalk, x, z)
		var rock := maxf(unwalk, tz)
		if rock > 0.01:
			# Paket A2: oben auf dem Massiv fast eben (wenig Relief), dafuer Platten mit kleinem Versatz (Fugen). A4: auch auf der
			# begehbaren Oberseite (tz); auf Landeflaechen (lz) Plattenversatz hoechstens PLATE_STEP_LAND, kaum Kleinrelief.
			var pk := maxf(mz, tz)
			relief += ROCK_SHAPE * rock * lerpf(1.0, MASSIF_TOP_RELIEF, pk) * land_k * (0.5 + 0.5 * _noise.get_noise_2d(x * 1.1 - 9.0, z * 1.1 + 2.0))
			if pk > 0.0:
				var pc: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(x, z)))
				var pi := _index(pc.x, pc.y)
				if pi >= 0 and _halde[pi] == 0:
					relief += lerpf(PLATE_STEP, PLATE_STEP_LAND, lz) * pk * _plate.get_noise_2d(x, z)
					# Runde 8: gerundete, abgetreppte Schollenkante (an der Fuge leicht abgesenkt).
					var pg := _plate_edge.get_noise_2d(x, z) + 1.0
					relief -= lerpf(PLATE_BEVEL, PLATE_BEVEL_LAND, lz) * pk * (1.0 - smoothstep(0.0, 0.22, pg))
		h += relief * flat_k * (1.0 - 0.85 * fw2)
	# Feste Regel: Kernkreis begehbarer Felder exakt auf Standhoehe.
	var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(x, z)))
	var i := _index(cell.x, cell.y)
	if i >= 0 and (_flags[i] & F_WALK) != 0:
		var center: Vector2 = HEX.axial_to_plane(Vector2(cell))
		var dist := Vector2(x, z).distance_to(center)
		var flat_tile := (_flags[i] & F_FLAT) != 0
		var r0 := FLAT_CORE_RADIUS if flat_tile else CORE_RADIUS
		var r1 := FLAT_CORE_FADE if flat_tile else CORE_FADE
		var exact := _stand[i] * height_step
		if dist <= r0:
			h = exact
		elif dist < r1:
			var w := 1.0 - smoothstep(r0, r1, dist)
			h = h + (exact - h) * w
		if (_flags[i] & F_MASSIF_TOP) != 0:
			# Paket A4: die Stufenbilder (Glaettung, Warp) der benachbarten Wand duerfen die Oberseite eines Feldes nicht absenken.
			h = maxf(h, exact - TOP_FLOOR_DROP)
	elif i >= 0 and (_flags[i] & F_CROWN) != 0:
		# Paket A4: Wandkrone - Glaettung/Warp duerfen die Krone nur nach aussen schieben, nie die Feldmitte unter T ziehen.
		var cdist := Vector2(x, z).distance_to(HEX.axial_to_plane(Vector2(cell)))
		var top_h := _vis[i] * height_step
		if h < top_h:
			h = h + (top_h - h) * (1.0 - smoothstep(CROWN_CORE, CROWN_FADE, cdist))
	out[0] = h
	out[1] = fw2
	out[2] = talus
	out[3] = eb
	out[4] = clampf(h_lv / max_level, 0.0, 1.0)
	out[5] = foot * height_step
	out[6] = 1.0 if foot_w > 0.0 else 0.0
	# Paket A2: Schuttfuss 0..1 (nur in Fusshoehe, nicht oben auf dem Massiv); Aufrufer mit 7 Werten bekommen ihn nicht.
	if out.size() > 7:
		var apron := 0.0
		if rg.has_apron:
			apron = clampf(rg.coarse(rg.c_apron, x, z), 0.0, 1.0) * (1.0 - smoothstep(1.4, 2.4, h - foot * height_step))
		out[7] = apron


## Paket A2: Wandband mit Absaetzen. lin 0..1 (Fuss bis Oberkante) -> 0..1, je Band zuerst ein fast waagerechter Absatz
## (LEDGE_SHARE), dann der steile Teil. Stetig, Endpunkte bleiben.
static func _terrace(lin: float) -> float:
	var t := clampf(lin, 0.0, 1.0) * LEDGES
	var band := floorf(t)
	if band >= LEDGES:
		return 1.0
	return (band + smoothstep(LEDGE_SHARE, 1.0, t - band)) / LEDGES


static func _make_cellular(seed_value: int, frequency: float, return_type: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	noise.cellular_jitter = 1.0
	noise.cellular_return_type = return_type
	return noise


static var _ov_tables: Array = []


## Je Gitterpunktart der Uebersicht (Feldmitte, drei Kantenmitten) die Felder unter einem Kasten von 1 Feld x 1 Hexreihe
## um den Punkt mit ihrem Flaechenanteil (8 x 8 Proben). Dieselbe Weichzeichnung wie die groben Zellen der Detailstufe.
static func _ensure_overview_tables() -> void:
	if not _ov_tables.is_empty():
		return
	for kind in range(4):
		var offset := Vector2(0.5 if (kind & 1) != 0 else 0.0, 0.5 if (kind & 2) != 0 else 0.0)
		var center: Vector2 = HEX.axial_to_plane(offset)
		var counts := {}
		for sx in range(8):
			for sz in range(8):
				var p := center + Vector2((float(sx) + 0.5) / 8.0 - 0.5, ((float(sz) + 0.5) / 8.0 - 0.5) * ROW)
				var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(p))
				counts[cell] = int(counts.get(cell, 0)) + 1
		var dq := PackedInt32Array()
		var dr := PackedInt32Array()
		var w := PackedFloat32Array()
		var keys: Array = counts.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
		for cell: Vector2i in keys:
			dq.append(cell.x)
			dr.append(cell.y)
			w.append(float(counts[cell]) / 64.0)
		_ov_tables.append([dq, dr, w])


## Uebersicht (2 Punkte je Feld, Punkte = Feldmitten und Kantenmitten): dieselbe Stufenzerlegung und dasselbe
## Wandprofil wie die Detailstufe, aber mit einem Kastenmittel um den Punkt statt des Rasters; ohne verschobene Kante,
## Kleinrelief und Kernkreis. Billig genug fuer die ganze Karte. q, r = Achsenkoordinaten in halben Schritten.
func overview_sample(q: float, r: float, out: PackedFloat32Array) -> void:
	_ensure_overview_tables()
	var q_half := absf(q - roundf(q)) > 0.25
	var r_half := absf(r - roundf(r)) > 0.25
	var kind := (1 if q_half else 0) | (2 if r_half else 0)
	var bq := floori(q) if q_half else roundi(q)
	var br := floori(r) if r_half else roundi(r)
	var table: Array = _ov_tables[kind]
	var tq: PackedInt32Array = table[0]
	var tr: PackedInt32Array = table[1]
	var tw: PackedFloat32Array = table[2]
	var count := tq.size()
	var ss := PackedFloat32Array()
	ss.resize(count)
	var same := true
	var flat := 0.0
	var massif := 0.0
	var fnum := 0.0
	var fden := 0.0
	for e in count:
		var i := _index(bq + tq[e], br + tr[e])
		var s := _stand_at(i)
		if i >= 0 and (_flags[i] & F_EXISTS) != 0:
			if (_flags[i] & F_FLAT) != 0:
				flat += tw[e]
			if (_flags[i] & F_MASSIF) != 0:
				massif += tw[e]
			var hd: int = _fhdiff[i]
			if hd != 0:
				var walls := 0
				var edges := 0
				for d in range(6):
					if (hd & (1 << d)) != 0:
						edges += 1
						if ((_wall[i] | _vwall[i]) & ~_vsoft[i] & (1 << d)) != 0:
							walls += 1
				fnum += tw[e] * float(walls) / float(edges)
				fden += tw[e]
		ss[e] = s
		if e > 0 and not is_equal_approx(s, ss[0]):
			same = false
	var h_lv := ss[0]
	var fels := 0.0
	var foot := ss[0]
	if not same:
		var levels: Array = []
		for s in ss:
			if not levels.has(s):
				levels.append(s)
		levels.sort()
		fels = fnum / fden if fden > 0.0 else 0.0
		var fw := smoothstep(0.3, 0.7, fels)
		var n := levels.size() - 1
		var bs := PackedFloat32Array()
		bs.resize(n)
		var active := 0.0
		for k in n:
			var thr: float = float(levels[k + 1]) - 0.01
			var b := 0.0
			for e in count:
				if ss[e] >= thr:
					b += tw[e]
			bs[k] = clampf(b, 0.0, 1.0)
			active += (float(levels[k + 1]) - float(levels[k])) * smoothstep(0.0, 0.06, bs[k]) * (1.0 - smoothstep(0.86, 0.98, bs[k]))
		var delta := maxf(active * height_step, 0.01)
		# Paket A4: Hangfuss wie in der Detailstufe (am Massiv MASSIF_TALUS_*), sonst weicht die Uebersicht von der Nahsicht ab.
		var mz := smoothstep(0.02, 0.25, massif)
		var tal := minf(clampf(delta * TALUS_SHARE, TALUS_MIN, lerpf(TALUS_MAX, MASSIF_TALUS_MAX, mz)), delta * 0.45)
		var ww := clampf((delta - tal) / WALL_TAN, WALL_MIN_WIDTH, lerpf(WALL_MAX_WIDTH, MASSIF_WALL_MAX, mz))
		var x_wb := WALL_TOP - ww
		var tw_used := lerpf(TALUS_WIDTH, MASSIF_TALUS_WIDTH, mz)
		var x_te := x_wb - tw_used
		h_lv = float(levels[0])
		foot = h_lv
		for k in n:
			var b := bs[k]
			var g := b
			if fw > 0.0 and b > 0.0 and b < 1.0:
				var d := (b - 0.5) * 0.95
				var gw := 0.0
				if d >= WALL_TOP:
					gw = 1.0
				elif d >= x_wb:
					var lin := (d - x_wb) / ww
					if mz > 0.0:
						lin = lerpf(lin, _terrace(lin), mz)
					gw = (tal + (delta - tal) * lin) / delta
				elif d > x_te:
					gw = tal / delta * pow((d - x_te) / tw_used, 1.7)
				g = b + (gw - b) * fw
			h_lv += (float(levels[k + 1]) - float(levels[k])) * g
	out[0] = h_lv * height_step
	out[1] = fels
	out[2] = 0.0
	out[3] = flat
	out[4] = clampf(h_lv / max_level, 0.0, 1.0)
	out[5] = foot * height_step
	out[6] = 1.0 if fels > 0.0 else 0.0
	if out.size() > 7:
		var ii := _index(roundi(q), roundi(r))
		out[7] = _apr[ii] if ii >= 0 and h_lv <= foot + 0.5 else 0.0


## hoehe(x, z) in Ebenen-Koordinaten (Feldeinheiten, wie HexGrid.axial_to_plane), Ergebnis in Welteinheiten.
func height_at(x: float, z: float) -> float:
	var out := PackedFloat32Array()
	out.resize(7)
	eval_in(region(chunk_of_plane(x, z)), x, z, out)
	return out[0]


## Ladezeit 29.11.: Hoehe in der Feldmitte (= height_at auf axial_to_plane(cell)), zwischengespeichert (Hauptfaden).
func cell_top_height(cell: Vector2i) -> float:
	_top_mutex.lock()
	var cached = _top_cache.get(cell)
	_top_mutex.unlock()
	if cached != null:
		return float(cached)
	var plane: Vector2 = HEX.axial_to_plane(Vector2(cell))
	var h := height_at(plane.x, plane.y)
	_top_mutex.lock()
	_top_cache[cell] = h
	_top_mutex.unlock()
	return h


func fels_at(x: float, z: float) -> float:
	var out := PackedFloat32Array()
	out.resize(7)
	eval_in(region(chunk_of_plane(x, z)), x, z, out)
	return out[1]


## Flaechennormale (Weltrichtung) aus zentralen Differenzen von hoehe.
func normal_at(x: float, z: float, eps: float = 0.05) -> Vector3:
	var hx := (height_at(x + eps, z) - height_at(x - eps, z)) / (2.0 * eps * cell_size)
	var hz := (height_at(x, z + eps) - height_at(x, z - eps)) / (2.0 * eps * cell_size)
	return Vector3(-hx, 1.0, -hz).normalized()


## Weltposition (x, z in Welteinheiten) -> Hoehe.
func height_at_world(world_x: float, world_z: float) -> float:
	return height_at(world_x / cell_size, world_z / cell_size)


func get_debug_snapshot() -> Dictionary:
	return {"bake_msec": bake_msec, "tiles": tile_count, "wall_edges": wall_edge_count, "height_edges": height_edge_count,
		"regions_built": region_build_count, "region_build_msec": float(region_build_usec) / 1000.0, "max_level": max_level,
		"height_step": height_step, "seed": map_seed}

class_name FrontierArtProfile
extends RefCounted
## Approved illustrated frontier family. Visual resources only; owns no map facts.

const PROFILE_ID := "frontier_illustrated_v1"
const GROUND_SHADER = preload("res://shaders/terrain/frontier_ground.gdshader")
const FIELD_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const SURFACE_COLORS := {
	"ground": Color("a65c40"),
	"sand": Color("cf8a57"),
	"road": Color("858973"),
	"rock": Color("af573b"),
	"water": Color("638f9a"),
}
var _materials: Dictionary = {}
var _blend: Dictionary = {}
var _blend_texture: ImageTexture
var _world_to_grid := Vector4(1,0,0,1)
var _reference_painted_palette := false
var homebase_palette: bool = false
var quiet_tactical_surface: bool = false
## Render-only: true when sand cells are narrow strips on firmer ground.
var trail_surface: bool = false
## Render-only: 1.0 paints roads into the ground, lower under a built road deck.
var road_paint_strength: float = 1.0

## Versuch Bodentexturen: kachelbare Texturen am Boden-Shader. Der Schalter ist
## global (alle Ansichten, alle Bodenmaterialien); AUS ergibt das bisherige Bild.
const GROUND_TILE_DIR := "res://art/ground_tiles_20261124/"
const GROUND_TILE_FILES := {
	"ground_tex_normal": "boden_11_fels_rot_ruhig.png",
	"ground_tex_gravel": "boden_09_fels_rot_geroell.png",
	"ground_tex_clay": "boden_06_lehm_rissig_rost.png",
	"ground_tex_rock": "boden_01_fels_dunkelrot.png",
	"ground_tex_base": "boden_03_basis_betonplatten.png",
	"ground_tex_paving": "boden_08_bodenplatten_graubraun.png",
	# Grafik 1 (27.11.): nur in der Einsatz-Stimmung benutzt (Shader-Schalter mission_variation).
	# 02 (comicartig, nur 512 px) bleibt bewusst draussen: Stilbruch zu den anderen Kacheln.
	"ground_tex_rock_canyon": "boden_04_canyon_geschichtet.png",
	"ground_tex_rock_light": "boden_05_sandstein_hell.png",
	"ground_tex_sand": "boden_07_staub_orange_kiesel.png",
	"ground_tex_paving_edge": "boden_10_staub_rot_grauplatten.png",
}
## Stellschrauben (die Vorgaben im Shader sind dieselben Werte).
const GROUND_TILE_METERS := 4.0       # Kantenlaenge einer Kachel in Metern, ein Feld ist etwa 1 m
const GROUND_TILE_BRIGHTNESS := 0.92  # die EINE Helligkeit fuer alle Bodentexturen
const GROUND_BASE_TILE_GAIN := 0.45   # Heimatbasis-Beton ist sehr hell, wird extra gedaempft
const GROUND_DETAIL_KEEP := 0.35      # Rest der zoomabhaengigen Abdunklung (Kiesel, Risse, Wellen)
## Paket K1: Kachel 04 an den Klippenwaenden (nur mit ground_tiles_enabled wirksam).
## Staerke 1.0 = volle Modulation um den Felston; 0 = exakt das bisherige Bild.
## Vorgabe 1.0: die Modulation bleibt auf 0,4 bis 1,8 begrenzt und aendert den Farbton nicht.
const CLIFF_TEXTURE_STRENGTH := 1.0
const CLIFF_TILE_METERS := 3.0        # Kantenlaenge einer Wandkachel in Metern
const CLIFF_TEX_OVERRIDE_ENV := "SB_CLIFF_TEX_OVERRIDE"
## Paket K2: Fuss der Klippenwand. Sandsaum im Shader (0 = kein Saum, Bild wie vorher) und Geroell als Sammelzeichnung.
## Sandsaum und Geröll verwenden das Metermaß des Einsatzfelds.
const CLIFF_FOOT_SAND_STRENGTH := 1.0
const CLIFF_FOOT_SAND_METERS := 0.8           # Hoehe des Saums an der Wand in Metern (Bjoern 28.11.)
const CLIFF_FOOT_UNITS_PER_METER := FIELD_SCALE.UNITS_PER_METER
const CLIFF_RUBBLE_ENABLED := true             # false = keine Steine am Wandfuss
const CLIFF_RUBBLE_DENSITY := 1.0              # 1 = im Mittel ein Stein je zwei Wandstuecke; 0 = keine
const CLIFF_RUBBLE_HIDE_SIZE := 56.0           # Kameragroesse, ab der das Geroell ausgeblendet ist (Uebersicht)
const CLIFF_RUBBLE_SHOW_MARGIN := 0.9          # Wieder-Einblenden erst unter 90 % davon (wie bei der Schattenweite)
const CLIFF_FOOT_OVERRIDE_ENV := "SB_CLIFF_FOOT_OVERRIDE"
static var ground_tiles_enabled: bool = true
static var _ground_tile_textures: Dictionary = {}
static var _ground_tile_materials: Array = []

static func ground_tiles_on() -> bool:
	return ground_tiles_enabled

## Legt den Schalter um und gibt ihn an alle noch lebenden Bodenmaterialien weiter.
static func set_ground_tiles(on: bool) -> void:
	ground_tiles_enabled = on
	var alive: Array = []
	for ref in _ground_tile_materials:
		var material = ref.get_ref()
		if material != null:
			material.set_shader_parameter("ground_tiles_enabled", on)
			alive.append(ref)
	_ground_tile_materials = alive

## Jedes Material mit dem Boden-Shader meldet sich hier an: Texturen setzen, Schalter uebernehmen.
static func register_ground_material(material: ShaderMaterial) -> void:
	material.set_shader_parameter("ground_tiles_enabled", ground_tiles_enabled)
	material.set_shader_parameter("ground_tile_meters", GROUND_TILE_METERS)
	material.set_shader_parameter("cliff_texture_strength", cliff_texture_strength())
	material.set_shader_parameter("cliff_tile_meters", CLIFF_TILE_METERS * FIELD_SCALE.UNITS_PER_METER)
	material.set_shader_parameter("cliff_foot_sand_strength", cliff_foot_sand_strength())
	material.set_shader_parameter("cliff_foot_sand_height", CLIFF_FOOT_SAND_METERS * CLIFF_FOOT_UNITS_PER_METER)
	material.set_shader_parameter("ground_tile_brightness", GROUND_TILE_BRIGHTNESS)
	material.set_shader_parameter("ground_base_tile_gain", GROUND_BASE_TILE_GAIN)
	material.set_shader_parameter("ground_detail_keep", GROUND_DETAIL_KEEP)
	for uniform_name in GROUND_TILE_FILES:
		material.set_shader_parameter(uniform_name, _ground_texture(String(uniform_name)))
	if _ground_tile_materials.size() >= 256:
		var alive: Array = []
		for ref in _ground_tile_materials:
			if ref.get_ref() != null:
				alive.append(ref)
		_ground_tile_materials = alive
	_ground_tile_materials.append(weakref(material))

## Wandtextur-Staerke: Profilwert, nur fuer Aufnahmen per Umgebungsvariable uebersteuerbar.
static func cliff_texture_strength() -> float:
	var text := OS.get_environment(CLIFF_TEX_OVERRIDE_ENV).strip_edges()
	if text != "" and text.is_valid_float():
		return clampf(text.to_float(), 0.0, 1.5)
	return CLIFF_TEXTURE_STRENGTH

## Paket K2: Umgebungsvariable SB_CLIFF_FOOT_OVERRIDE (nur Aufnahmen): 0 = Saum und Geroell aus, 1 = beides an; sonst -1.
static func cliff_foot_override() -> int:
	var text := OS.get_environment(CLIFF_FOOT_OVERRIDE_ENV).strip_edges()
	if text == "0":
		return 0
	if text == "1":
		return 1
	return -1

static func cliff_foot_sand_strength() -> float:
	var mode := cliff_foot_override()
	if mode == 0:
		return 0.0
	if mode == 1:
		return maxf(CLIFF_FOOT_SAND_STRENGTH, 1.0)
	return maxf(CLIFF_FOOT_SAND_STRENGTH, 0.0)

static func cliff_rubble_enabled() -> bool:
	var mode := cliff_foot_override()
	if mode >= 0:
		return mode == 1
	return CLIFF_RUBBLE_ENABLED

static func cliff_rubble_density() -> float:
	if not cliff_rubble_enabled():
		return 0.0
	return maxf(CLIFF_RUBBLE_DENSITY, 0.0)

## Geroell zeigen? Ausgeblendet ab Kameragroesse CLIFF_RUBBLE_HIDE_SIZE; zurueck erst unter 90 % (keine Flackerkante).
static func cliff_rubble_visible_for_size(size: float, previously_visible: bool) -> bool:
	if previously_visible:
		return size <= CLIFF_RUBBLE_HIDE_SIZE
	return size <= CLIFF_RUBBLE_HIDE_SIZE * CLIFF_RUBBLE_SHOW_MARGIN

## Die Texturen kommen mit Mipmaps an den Shader, auch wenn der Import keine erzeugt hat.
static func _ground_texture(uniform_name: String) -> Texture2D:
	if _ground_tile_textures.has(uniform_name):
		return _ground_tile_textures[uniform_name]
	var source := load(GROUND_TILE_DIR + String(GROUND_TILE_FILES[uniform_name])) as Texture2D
	var result: Texture2D = source
	if source != null:
		var image := source.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			if not image.has_mipmaps():
				image.generate_mipmaps()
			result = ImageTexture.create_from_image(image)
	_ground_tile_textures[uniform_name] = result
	return result

func surface_color(surface_type: String) -> Color:
	return SURFACE_COLORS.get(surface_type, SURFACE_COLORS["ground"])

## Grafik S1: Staubfarbe fuer Modelle (frontier_model_dust.gdshader) = Bodenton, Richtung Sediment aufgehellt.
## Heimatbasis nimmt den Ton ihres Bodens (Mitte der "earth"-Farben im Boden-Shader), Einsatzkarten den Bodenton der Karte.
const DUST_SEDIMENT := Color(0.73, 0.51, 0.33)  # wie sediment_color im Boden-Shader
const HOMEBASE_GROUND := Color(0.595, 0.337, 0.222)
const DUST_SEDIMENT_MIX := 0.40

func dust_color() -> Color:
	var ground: Color = HOMEBASE_GROUND if homebase_palette else surface_color("ground")
	return ground.lerp(DUST_SEDIMENT, DUST_SEDIMENT_MIX)

func surface_material_for(surface_type: String, slope_softening: float = 0.0) -> ShaderMaterial:
	# Karten-Grundflaeche 05.12.: Die Heimatbasis zeigt ihre Wege als gebaute Pfade (Strichmarkierung, Decks).
	# Ihre gespeicherten Strassenfelder bleiben Kartenwahrheit, werden aber wie der umgebende Boden gezeichnet
	# (zusammen mit homebase_palette im Bodenshader, der dort das Strassengewicht der Maske ignoriert).
	if homebase_palette and surface_type == "road":
		surface_type = "ground"
	return material_for(surface_color(surface_type), false, surface_type == "road", slope_softening)

func material_for(color: Color, rock: bool = false, paved: bool = false, slope_softening: float = 0.0) -> ShaderMaterial:
	var key := "%s:%s:%s:%0.2f" % [color.to_html(), str(rock), str(paved), slope_softening]
	if _materials.has(key):
		return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("rock_strata", rock)
	material.set_shader_parameter("paved_surface", paved)
	material.set_shader_parameter("slope_normal_softening", slope_softening)
	# Location-specific wear belongs to authored dressing, never generic maps.
	material.set_shader_parameter("authored_paving_wear", false)
	register_ground_material(material)
	_apply_blend(material,rock)
	_materials[key] = material
	return material

## Paket L1 (Gelaende Stufe 4): ein Material fuer das ganze Landschafts-Netz (Boden, Hang, Wand).
## Bodenfarbe und Strassen/Sand/Fels kommen wie bei den Hexkappen aus der Oberflaechenmaske.
const LANDSCAPE_WALL_COLOR := Color("a56847")   # = Felsfarbe der bisherigen Klippenflaechen
const LANDSCAPE_HEIGHT_LIGHT := 0.20
const LANDSCAPE_BAND_STRENGTH := 0.55
const LANDSCAPE_WALL_TEXTURE_MIX := 0.35

## ---- Paket L2 (Gelaende Stufe 4, Licht und Farbe) ----------------------------------
## Alles hier wirkt NUR mit dem Schalter "Gelaende: Landschaft" (landscape_material, Sonne und Wolken setzt die Ansicht nur
## dann). Jeder Punkt hat seinen eigenen Wert; 0 = Punkt aus. Fuer Aufnahmen und Pruefer: Umgebungsvariable SB_L2_PUNKTE
## ("" = alle wie hier eingestellt, "0" = keiner, sonst Liste wie "1,3,5"; Nummern siehe unten) und SB_L2_WOLKEN_STOP=1
## (Wolken stehen still). Ins Esc-Menue kommt nur der Hauptschalter, keiner dieser Werte.
## 1 Tiefenbilder (Normal-Texturen zu den Kacheln, tools/boden_normalen_erzeugen.py): Staerke der Kippung, 0 = aus
## 2 Sonne flacher auf Einsatzkarten: Hoehenwinkel in Grad (Vorgabe sonst 52), 0 = aus (nur mit Einsatz-Stimmung)
## 3 Hoehe in der Farbe: Staerke 0..1, 0 = aus (dann der einfache L1-Helligkeitswert)
## 4 Heller Saum an Oberkanten / dunkler Fuss (L2_EDGE_STRENGTH) und kraeftige Farbbaender in den Waenden (L2_WALL_BANDS)
## 5 Wolkenschatten: Staerke 0..1 (0 = aus), Tempo in Welteinheiten je Sekunde, Wellenlaenge in Welteinheiten
## 6 Uebersicht ruhiger: ab dieser Kameragroesse weich eingeblendet (0 = aus)
## 7 Wege als ausgefahrene Erdspuren: Staerke, 0 = aus
const L2_ENV := "SB_L2_PUNKTE"
const L2_CLOUD_FREEZE_ENV := "SB_L2_WOLKEN_STOP"
const L2_NORMAL_STRENGTH := 0.65
const L2_SUN_PITCH_DEGREES := 35.0   # Paket A2 Runde 1: 38 -> 35 (Auftrag "etwa 35 Grad")
## ---- Paket A2 Stellschraube 2 (Schaukasten 29.11.): Schatten, nur mit Landschaft ----
## Befund: Mit SHADOW_ORTHOGONAL (eine Kaskade, apply_light) zeichnet Godot 4.6 bei dieser Kamera (orthogonal, fern 4000)
## GAR KEINEN Sonnenschatten (Gegenprobe im Schaukasten: Klotz und Massiv werfen nichts; dieselbe Sonne mit
## PARALLEL_2/4_SPLITS wirft Schatten). Die Schatten fehlen also im Spiel, nicht nur in den Aufnahmen.
## Landschaft nimmt darum vier Teilungen mit weichem Uebergang; die Schattenweite folgt weiter den Stufen unten.
## Gierung: Schatten fallen im Bild nach rechts und leicht nach unten (Zielbild); Umgebungslicht und Rueckschein der Waende
## gesenkt, damit die Schattenseite einer Wand unter 25 % Helligkeit kommt.
## Runde 3: Gierung -54 -> -40 (Sonne etwas weiter vorn: Vorderwaende bekommen Licht, kein "Vorhang" aus Eigenschatten;
## Schatten fallen nach rechts), Umgebungslicht 0,36 -> 0,44 und Rueckschein 0,30 -> 0,45 (Bild war zu dunkel).
## Runde 4 (Stellschraube 2): Gierung -10 - Sonne vorn links (im Bild links, zur Kamera hin): Vorderseite hell, rechte
## Seitenflaechen im Schatten (< 25 %), Schatten fallen nach rechts (leicht nach oben) wie im Zielbild.
const L2_SUN_YAW_DEGREES := -10.0
## Runde 5: Schatten am Boden war nur 0,67 x Licht (z34) -> weniger Himmelslicht, staerkere Sonne (R4 0,38 / 1,10).
const A2_LANDSCAPE_AMBIENT_ENERGY := 0.15   # Einsatz sonst 0,60 (R3 0,44: rechte Wand 26 %; 0,26: Schatten noch 0,67 x Licht)
const A2_LANDSCAPE_SUN_ENERGY := 1.18   # Runde 8 (R5-R7 1,30): Bild 3-5 Punkte zu hell     # Sonne staerker (sonst 0,98), damit Boden und Vorderseite hell bleiben
const A2_LANDSCAPE_WALL_BOUNCE := 0.05      # Anteil des warmen Rueckscheins (1 = bisher; R3 0,45: rechte Wand 33 %, 0,15: 28 %)
## Runde 3 (Stellschraube 1/6): ruhigere Wand - wenige breite, blassere Baender, weniger Kacheltextur (L1: 0,55 / 0,35).
const A2_WALL_CALM := 1.0
## Runde 4: Schattenseite der Wand dunkler/erdiger (Albedo x0,62, entsaettigt); rot leuchtete sie trotz 26 % Helligkeit.
const A2_SHADE_SIDE := 1.0
## Runde 5 (Stellschraube 2): Schlagschatten kraeftig und hart; (Stellschraube 5/6) Ebene ohne Fleckteppich, Duenen.
const A2_SHADOW_OPACITY := 0.96
const A2_SHADOW_BLUR := 0.8
const A2_GROUND_UNIFY := 0.85
const A2_BAND_STRENGTH := 0.30
const A2_WALL_TEXTURE_MIX := 0.05   # Runde 6 (R3-R5 0,15): Kacheltextur auf der Wand fast aus
## Paket A2 Runde 2: Schuttfuss (Stellschraube 3) und Hochflaeche (Stellschraube 4) im Bodenshader; 0 = aus (Stand Runde 1).
const A2_SHADOW_BIAS := 0.10
const A2_SHADOW_NORMAL_BIAS := 1.2
const A2_APRON_STRENGTH := 1.0
const A2_PLATEAU_STRENGTH := 1.0
const L2_HEIGHT_COLOR := 1.0
const L2_EDGE_STRENGTH := 1.0
const L2_CURVATURE_SCALE := 0.06      # Kruemmung (Laplace, 1/Welteinheit) mal diesem Wert = 1: voller Saum
const L2_WALL_BANDS := 1.0
const L2_CLOUD_STRENGTH := 0.34
const L2_CLOUD_SPEED := 0.45          # Welteinheiten je Sekunde (Richtung unten rechts)
const L2_CLOUD_WAVELENGTH := 44.0     # Welteinheiten
const L2_CLOUD_STEP_SECONDS := 0.2    # Wolkenlage wird so oft neu gesetzt (das Bild wird nur dann neu gezeichnet)
const L2_CALM_FROM_SIZE := 56.0       # ab dieser Kameragroesse beginnt die ruhige Uebersicht
const L2_CALM_TO_SIZE := 76.0         # ab hier voll
const L2_ROAD_TRACKS := 1.0
const L2_NORMAL_FILES := {
	"ground_nrm_normal": "boden_11_fels_rot_ruhig_normal.png",
	"ground_nrm_gravel": "boden_09_fels_rot_geroell_normal.png",
	"ground_nrm_clay": "boden_06_lehm_rissig_rost_normal.png",
	"ground_nrm_rock_canyon": "boden_04_canyon_geschichtet_normal.png",
	"ground_nrm_rock_light": "boden_05_sandstein_hell_normal.png",
	"ground_nrm_sand": "boden_07_staub_orange_kiesel_normal.png",
	"ground_nrm_paving": "boden_08_bodenplatten_graubraun_normal.png",
}
## Paket L4: Staubdunst ueber dem Ring hinter dem Kartenrand. Abstand in Feldern vom Kartenrechteck; ab START mischt der Boden
## (und die fernen Felsen) zur Dunstfarbe, bei END voll. Farbe nahe am Himmelston hinter der Karte (mission_sky offmap_color).
const L4_HAZE_START := 14.0
const L4_HAZE_END := 62.0
const L4_HAZE_STRENGTH := 1.0
const L4_HAZE_COLOR := Color(0.705, 0.45, 0.362)
## Paket L4n: Nebel des Krieges setzt sich im Ring fort (Ring = nie gesehen). Nach FADE Feldern nur noch FAR der Staerke.
const L4N_FOG_FAR := 0.8
const L4N_FOG_FADE := 40.0
static var _l2_points_cache: String = "\u0001"
static var _l2_points: Array = []
static var _l2_normal_textures: Dictionary = {}
static var _l2_cloud_active := false
var _l2_calm_value := 0.0


## Ist der L2-Punkt n (1..7) an? Ohne Umgebungsvariable: alle.
static func l2_point_on(n: int) -> bool:
	var text := OS.get_environment(L2_ENV).strip_edges()
	if text != _l2_points_cache:
		_l2_points_cache = text
		_l2_points = []
		for part in text.split(",", false):
			if part.strip_edges().is_valid_int():
				_l2_points.append(part.strip_edges().to_int())
	if text == "":
		return true
	return _l2_points.has(n)


## Richtung zur Sonne (wie sun_direction_world im Bodenshader) fuer Drehung (-pitch, yaw, 0).
static func sun_direction_for_pitch(pitch_degrees: float, yaw_degrees: float = L2_SUN_YAW_DEGREES) -> Vector3:
	var basis := Basis.from_euler(Vector3(deg_to_rad(-pitch_degrees), deg_to_rad(yaw_degrees), 0.0), EULER_ORDER_YXZ)
	return basis.z.normalized()


static func l2_sun_pitch() -> float:
	return L2_SUN_PITCH_DEGREES if l2_point_on(2) else 0.0


## Flachere Sonne der Einsatzkarten (nur Landschaft): nur der Hoehenwinkel aendert sich, Farbe und Schatten bleiben.
func apply_landscape_light(light: DirectionalLight3D) -> void:
	var pitch := l2_sun_pitch()
	if pitch <= 0.0:
		return
	light.rotation_degrees = Vector3(-pitch, L2_SUN_YAW_DEGREES, 0.0)
	# Flachere Sonne: kleinere Schattenversatz-Werte gegen abgehobene Schatten, groesserer Normalversatz gegen Streifen.
	light.shadow_bias = 0.05
	light.shadow_normal_bias = 0.30
	# Paket A2: SHADOW_ORTHOGONAL zeichnet hier keinen Schatten (siehe oben) -> vier Teilungen, Uebergaenge weich.
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_blend_splits = true
	light.light_energy = A2_LANDSCAPE_SUN_ENERGY
	# Runde 5: harter, kraeftiger Schlagschatten (Einsatz sonst Deckkraft 0,70, Weichzeichnung 1,8).
	light.shadow_opacity = A2_SHADOW_OPACITY
	light.shadow_blur = A2_SHADOW_BLUR
	# Runde 2 (Fehlerbehebung Runde 1): schraege Aknestreifen auf Boden/Platte und Streifen auf streifend beschienenen
	# Waenden (Differenzbild Schatten an/aus) -> groessere Versaetze.
	light.shadow_bias = A2_SHADOW_BIAS
	light.shadow_normal_bias = A2_SHADOW_NORMAL_BIAS


## Paket A2: Umgebungslicht der Einsatz-Stimmung mit Landschaft (nach apply_mission_environment).
func apply_landscape_environment(environment: Environment) -> void:
	environment.ambient_light_energy = A2_LANDSCAPE_AMBIENT_ENERGY


static func l2_cloud_strength() -> float:
	return L2_CLOUD_STRENGTH if l2_point_on(5) else 0.0


static func is_cloud_active() -> bool:
	return _l2_cloud_active


static func l2_cloud_frozen() -> bool:
	return OS.get_environment(L2_CLOUD_FREEZE_ENV).strip_edges() == "1"


## Setzt den globalen Wolkenwert (project.godot shader_globals). Staerke 0 = aus.
static func set_cloud_shadow(strength: float, time_seconds: float) -> void:
	if strength <= 0.0:
		if _l2_cloud_active:
			RenderingServer.global_shader_parameter_set("sb_cloud_shadow", Vector4(0.0, 0.0, 0.0, 1.0 / L2_CLOUD_WAVELENGTH))
			_l2_cloud_active = false
		return
	var t := 0.0 if l2_cloud_frozen() else time_seconds
	var drift := Vector2(0.8, 0.6).normalized() * L2_CLOUD_SPEED * t
	RenderingServer.global_shader_parameter_set("sb_cloud_shadow",
		Vector4(strength, -drift.x + 17.0, -drift.y + 5.0, 1.0 / L2_CLOUD_WAVELENGTH))
	_l2_cloud_active = true


## Punkt 6: Anteil Uebersicht 0..1 aus der Kameragroesse. Gibt true zurueck, wenn sich der Wert aenderte.
func update_landscape_calm(camera_size: float) -> bool:
	var value := 0.0
	if l2_point_on(6):
		value = snappedf(smoothstep(L2_CALM_FROM_SIZE, L2_CALM_TO_SIZE, camera_size), 0.01)
	if is_equal_approx(value, _l2_calm_value):
		return false
	_l2_calm_value = value
	var material = _materials.get("landscape")
	if material != null:
		material.set_shader_parameter("l2_calm", value)
	return true


static func _l2_normal_texture(uniform_name: String) -> Texture2D:
	if _l2_normal_textures.has(uniform_name):
		return _l2_normal_textures[uniform_name]
	var source := load(GROUND_TILE_DIR + String(L2_NORMAL_FILES[uniform_name])) as Texture2D
	var result: Texture2D = source
	if source != null:
		var image := source.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			if not image.has_mipmaps():
				image.generate_mipmaps()
			result = ImageTexture.create_from_image(image)
	_l2_normal_textures[uniform_name] = result
	return result


## Paket L4: Dunst ueber dem Ring einschalten. rect_world = Kartenrechteck in Welteinheiten (x, z); leeres Rechteck = aus.
func set_landscape_haze(rect_world: Rect2, strength: float = L4_HAZE_STRENGTH) -> void:
	var material := landscape_material()
	if rect_world.size.x <= 0.0 or rect_world.size.y <= 0.0 or strength <= 0.0:
		material.set_shader_parameter("l4_haze_strength", 0.0)
		return
	material.set_shader_parameter("l4_haze_rect", Vector4(rect_world.position.x, rect_world.position.y, rect_world.end.x, rect_world.end.y))
	material.set_shader_parameter("l4_haze_strength", strength)


## Dunstanteil 0..1 fuer einen Abstand vom Kartenrechteck in Feldern (gleiche Kurve wie im Bodenshader).
static func l4_haze_for_distance(distance_cells: float) -> float:
	return smoothstep(L4_HAZE_START, L4_HAZE_END, distance_cells) * L4_HAZE_STRENGTH


## Paket L4n: Nebel des Krieges im Ring. strength = Staerke am Kartenrand (0 = aus), color = Nebelton, far = Anteil der Staerke
## in L4N_FOG_FADE Feldern Abstand (die Form des Ringgelaendes bleibt erkennbar). Wirkt nur ausserhalb des Kartenrechtecks.
func set_landscape_fog(strength: float, color: Color, far: float = L4N_FOG_FAR) -> void:
	var material := landscape_material()
	material.set_shader_parameter("l4n_fog_color", Color(color.r, color.g, color.b))
	material.set_shader_parameter("l4n_fog_strength", clampf(strength, 0.0, 1.0))
	material.set_shader_parameter("l4n_fog_far", clampf(far, 0.0, 1.0))
	material.set_shader_parameter("l4n_fog_fade", L4N_FOG_FADE)


## Nebelanteil 0..1 fuer einen Abstand vom Kartenrechteck in Feldern (gleiche Kurve wie im Bodenshader).
static func l4n_fog_for_distance(strength: float, distance_cells: float, far: float = L4N_FOG_FAR) -> float:
	return clampf(strength, 0.0, 1.0) * lerpf(1.0, far, smoothstep(0.0, L4N_FOG_FADE, distance_cells))


func landscape_material() -> ShaderMaterial:
	var key := "landscape"
	if _materials.has(key):
		return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("base_color", surface_color("ground"))
	material.set_shader_parameter("rock_strata", false)
	material.set_shader_parameter("paved_surface", false)
	material.set_shader_parameter("slope_normal_softening", 0.0)
	material.set_shader_parameter("authored_paving_wear", false)
	material.set_shader_parameter("landscape_mode", true)
	material.set_shader_parameter("landscape_wall_color", LANDSCAPE_WALL_COLOR)
	material.set_shader_parameter("landscape_height_light", LANDSCAPE_HEIGHT_LIGHT)
	material.set_shader_parameter("landscape_band_strength", A2_BAND_STRENGTH)
	material.set_shader_parameter("landscape_wall_texture_mix", A2_WALL_TEXTURE_MIX)
	material.set_shader_parameter("a2_wall_calm", A2_WALL_CALM)
	material.set_shader_parameter("a2_shade_side", A2_SHADE_SIDE)
	material.set_shader_parameter("a2_ground_unify", A2_GROUND_UNIFY)
	# Paket L2: jeder Punkt einzeln (siehe oben); 0 = aus.
	material.set_shader_parameter("l2_normal_strength", L2_NORMAL_STRENGTH if l2_point_on(1) else 0.0)
	material.set_shader_parameter("l2_height_color", L2_HEIGHT_COLOR if l2_point_on(3) else 0.0)
	material.set_shader_parameter("l2_edge_strength", L2_EDGE_STRENGTH if l2_point_on(4) else 0.0)
	material.set_shader_parameter("l2_wall_bands", L2_WALL_BANDS if l2_point_on(4) else 0.0)
	material.set_shader_parameter("l2_curvature_scale", L2_CURVATURE_SCALE)
	material.set_shader_parameter("l2_road_tracks", L2_ROAD_TRACKS if l2_point_on(7) else 0.0)
	material.set_shader_parameter("l2_calm", _l2_calm_value)
	material.set_shader_parameter("l4_haze_color", L4_HAZE_COLOR)
	material.set_shader_parameter("l4_haze_range", Vector2(L4_HAZE_START, L4_HAZE_END))
	material.set_shader_parameter("l4_haze_strength", 0.0)
	material.set_shader_parameter("landscape_wall_bounce", A2_LANDSCAPE_WALL_BOUNCE)
	material.set_shader_parameter("a2_apron_strength", A2_APRON_STRENGTH)
	material.set_shader_parameter("a2_plateau_strength", A2_PLATEAU_STRENGTH)
	if l2_point_on(1):
		for uniform_name in L2_NORMAL_FILES:
			material.set_shader_parameter(uniform_name, _l2_normal_texture(String(uniform_name)))
	if _mission_sun_pitch_wanted():
		material.set_shader_parameter("sun_direction_world", sun_direction_for_pitch(l2_sun_pitch()))
	register_ground_material(material)
	_apply_blend(material, false)
	_materials[key] = material
	return material

func apply_environment(environment: Environment) -> void:
	environment.background_color = Color("aa6e58")
	# Grafikpass R1: cooler sky fill against a warmer sun, so shaded faces
	# turn towards violet-blue as in the landscape references.
	environment.ambient_light_color = Color("a9b6d8")
	environment.ambient_light_energy = 0.36
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	# Lower exposure keeps cream hulls and petrol roofs from clipping to white.
	environment.tonemap_exposure = 0.84
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.05
	environment.adjustment_saturation = 1.0
	environment.ssao_enabled = true
	environment.ssao_radius = 0.22
	environment.ssao_intensity = 1.35

func apply_light(light: DirectionalLight3D) -> void:
	light.light_color = Color("ffe9c9")
	light.light_energy = 0.98
	light.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	light.shadow_opacity = 0.72
	light.shadow_blur = 1.8
	# One cascade: texel size is constant across the picture and there are no
	# cascade seams that travel through the view while zooming.
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_fade_start = 0.95
	light.shadow_normal_bias = 0.25
	light.shadow_bias = 0.04
	if homebase_palette or quiet_tactical_surface:
		# Flat rock crowns and wide ground showed striped self-shadowing.
		# That was tuned against four cascades with a large bias (1.0 / 0.075),
		# which detached shadows from building bases. With one cascade the
		# texel size is the same everywhere, so the small bias above holds;
		# flat ground caps cast no shadow anyway (hex_ground_batch.gd).
		light.shadow_normal_bias = 0.25
		light.shadow_bias = 0.04
	# Start width; the map view re-sets it from the camera size (see below).
	light.directional_shadow_max_distance = SHADOW_DISTANCE_STAGES[0][1]

## ---- Grafik 1 (27.11.): Einsatz-Stimmung -------------------------------------
## Nur Darstellung. Wird von der Kartenansicht NUR eingeschaltet, wenn der Einsatz
## sie ausdruecklich anfordert (set_mission_atmosphere_enabled); Heimatbasis,
## Raumstation und Karteneditor bleiben bei ihren Werten.
const MISSION_SKY_SHADER = preload("res://shaders/terrain/mission_sky.gdshader")
const MISSION_SHADOW_OPACITY := 0.70
const MISSION_AMBIENT_ENERGY := 0.60       # Sky-Ambient: Verlauf violett (oben) bis rostorange (unten)
const MISSION_AMBIENT_COLOR := Color("9c8aa8")  # nur Rueckfall/Anzeige, solange die Quelle der Himmel ist
const MISSION_BACKGROUND_COLOR := Color("8f5a44")  # Kartenrand: staubiger Bodenton, etwas dunkler als der Boden
const MISSION_FOG_COLOR := Color("c9996f")  # warmer Staub
const MISSION_FOG_HEIGHT := 1.0             # Meter ueber der Bodenebene: darunter sammelt sich Staub
const MISSION_FOG_HEIGHT_DENSITY := 0.07
const MISSION_GLOW_THRESHOLD := 1.5
const MISSION_GLOW_INTENSITY := 0.30
const MISSION_GRID_COLOR := Color(0.36, 0.19, 0.12, 1.0)  # warme dunkle Rosttinte (Elfenbein war in Nahsicht zu auffaellig)
const MISSION_GRID_ALPHA_NEAR := 0.28
const MISSION_GRID_ALPHA_FAR := 0.12
const MISSION_GRID_FADE_FROM := 34.0        # Kameragroesse "Standard"
const MISSION_GRID_FADE_TO := 90.0
const MISSION_SSAO_OFF_ABOVE := 56.0        # SSAO nur ab Standard-Zoom; Hysterese gegen Flackern
const MISSION_SSAO_ON_BELOW := 48.0
const MISSION_VARIATION_STRENGTH := 1.0
var mission_atmosphere: bool = false
var _mission_sky: Sky

func apply_mission_environment(environment: Environment, ssao_on: bool, draw_sky: bool) -> void:
	if _mission_sky == null:
		_mission_sky = Sky.new()
		var sky_material := ShaderMaterial.new()
		sky_material.shader = MISSION_SKY_SHADER
		_mission_sky.sky_material = sky_material
		_mission_sky.radiance_size = Sky.RADIANCE_SIZE_32
	if environment.sky != _mission_sky:
		environment.sky = _mission_sky
	# draw_sky=false (echte Karten mit eigenem dunklen Aussenrand) zeichnet die Farbe,
	# nutzt den Himmel aber trotzdem fuer das Umgebungslicht.
	# Nachbesserung 27.11.: der sichtbare Himmelsverlauf liess die Karte wie eine Insel in der
	# Luft schweben. Der Himmel zeichnet hinter der Karte darum einen einfarbigen staubigen
	# Bodenton (mission_sky.gdshader, offmap_color); sein Verlauf speist nur das Umgebungslicht.
	# (BG_COLOR mit demselben Ton wurde unter ACES fast schwarz.)
	environment.background_mode = Environment.BG_SKY if draw_sky else Environment.BG_COLOR
	if draw_sky:
		environment.background_color = MISSION_BACKGROUND_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_color = MISSION_AMBIENT_COLOR
	environment.ambient_light_energy = MISSION_AMBIENT_ENERGY
	environment.ssao_enabled = ssao_on
	# Duenner Staub nur in Senken: ohne Entfernungsnebel, nur Hoehennebel unter MISSION_FOG_HEIGHT.
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_density = 0.0
	environment.fog_light_color = MISSION_FOG_COLOR
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.0
	environment.fog_aerial_perspective = 0.0
	environment.fog_sky_affect = 0.0
	environment.fog_height = MISSION_FOG_HEIGHT
	environment.fog_height_density = MISSION_FOG_HEIGHT_DENSITY
	# Glow nur fuer sehr helle Stellen (Lampen, Muendungsfeuer, Triebwerke).
	environment.glow_enabled = true
	environment.glow_hdr_threshold = MISSION_GLOW_THRESHOLD
	environment.glow_intensity = MISSION_GLOW_INTENSITY
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

func apply_mission_light(light: DirectionalLight3D) -> void:
	light.light_color = Color("ffe9c9")
	light.shadow_opacity = MISSION_SHADOW_OPACITY

static func mission_ssao_wanted(camera_size: float, previously_on: bool) -> bool:
	return camera_size <= (MISSION_SSAO_OFF_ABOVE if previously_on else MISSION_SSAO_ON_BELOW)

## Gitter-Deckkraft zur Kameragroesse: 0,35 bis Standard-Zoom, dann weich Richtung 0,15.
## In Hundertstel gerundet, damit sich beim Zoomen nicht jeden Schritt etwas aendert.
static func mission_grid_alpha(camera_size: float) -> float:
	var t := smoothstep(MISSION_GRID_FADE_FROM, MISSION_GRID_FADE_TO, camera_size)
	return snappedf(lerpf(MISSION_GRID_ALPHA_NEAR, MISSION_GRID_ALPHA_FAR, t), 0.01)

## Schaltet die Einsatz-Stimmung des Bodens (Rauschen, neue Kacheln) an allen Materialien dieses Profils.
func set_mission_atmosphere(on: bool) -> void:
	if mission_atmosphere == on:
		return
	mission_atmosphere = on
	for material in _materials.values():
		material.set_shader_parameter("mission_variation", _mission_variation_value())
	var landscape = _materials.get("landscape")
	if landscape != null:
		landscape.set_shader_parameter("sun_direction_world", sun_direction_for_pitch(l2_sun_pitch()) if _mission_sun_pitch_wanted() else Vector3(-0.326, 0.788, 0.522))


## Punkt 2: flachere Sonne nur in der Einsatz-Stimmung.
func _mission_sun_pitch_wanted() -> bool:
	return mission_atmosphere and not homebase_palette and l2_sun_pitch() > 0.0


func _mission_variation_value() -> float:
	return MISSION_VARIATION_STRENGTH if mission_atmosphere and not homebase_palette else 0.0

## Shadow reach in fixed stages tied to the orthogonal camera size S: the
## camera sits about 1.32 * S from the focus and the top edge of the picture
## about 2.03 * S, so every stage keeps width >= 2.1 * S up to its end size.
## Inside a stage the width never changes (no moving cascade or texel grid).
## `previous` is the width used so far (0 for none); stepping down needs a 10 %
## margin, so wheel steps back and forth over a stage edge do not flip it.
const SHADOW_DISTANCE_STAGES := [[26.0, 60.0], [50.0, 110.0], [115.0, 250.0]]
const SHADOW_DISTANCE_REACH := 2.1
const SHADOW_DISTANCE_ROUND := 50.0
const SHADOW_DISTANCE_SHRINK_MARGIN := 0.9

static func _shadow_distance_stage(size: float) -> float:
	for stage in SHADOW_DISTANCE_STAGES:
		if size <= float(stage[0]):
			return float(stage[1])
	return ceilf(SHADOW_DISTANCE_REACH * size / SHADOW_DISTANCE_ROUND) * SHADOW_DISTANCE_ROUND

static func shadow_distance_for_size(size: float, previous: float) -> float:
	var wanted := _shadow_distance_stage(size)
	if previous <= wanted:
		return wanted
	# Smaller than before: only drop when the size is clearly inside the lower stage.
	var lowered := _shadow_distance_stage(size / SHADOW_DISTANCE_SHRINK_MARGIN)
	return minf(previous, lowered)

## prebuilt: Ergebnis von terrain_surface_blend.build(tiles), wenn schon im Pool gerechnet (Reviewfix P1, Kartenvorbereitung).
func configure_surface_blend(tiles: Array, axis_q: Vector2, axis_r: Vector2, prebuilt = null) -> void:
	_blend=prebuilt if prebuilt is Dictionary else load("res://scripts/terrain/terrain_surface_blend.gd").build(tiles)
	if _blend.is_empty(): return
	var sand_cells := 0
	for tile in tiles:
		if String(tile.surface_type) == "sand": sand_cells += 1
	trail_surface = sand_cells > 0 and float(sand_cells) < float(tiles.size()) * 0.30
	_blend_texture=ImageTexture.create_from_image(_blend.image)
	var inverse := Transform2D(axis_q,axis_r,Vector2.ZERO).affine_inverse()
	_world_to_grid=Vector4(inverse.x.x,inverse.y.x,inverse.x.y,inverse.y.y)
	for material in _materials.values(): _apply_blend(material,bool(material.get_shader_parameter("rock_strata")))

func set_reference_painted_palette(enabled: bool) -> void:
	if _reference_painted_palette == enabled:
		return
	_reference_painted_palette = enabled
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter("reference_painted_palette", enabled)


func _apply_blend(material: ShaderMaterial, rock: bool) -> void:
	material.set_shader_parameter("reference_painted_palette", _reference_painted_palette)
	material.set_shader_parameter("homebase_palette", homebase_palette)
	material.set_shader_parameter("mission_variation", _mission_variation_value())
	material.set_shader_parameter("quiet_tactical_surface", quiet_tactical_surface)
	material.set_shader_parameter("trail_surface", trail_surface and not rock)
	material.set_shader_parameter("road_paint_strength", road_paint_strength)
	material.set_shader_parameter("surface_blending",not rock and not _blend.is_empty())
	if rock or _blend.is_empty(): return
	material.set_shader_parameter("surface_mask",_blend_texture)
	material.set_shader_parameter("surface_bounds",_blend.bounds)
	material.set_shader_parameter("world_to_grid",_world_to_grid)

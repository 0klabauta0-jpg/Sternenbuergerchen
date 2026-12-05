shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec4 base_color : source_color = vec4(0.76, 0.49, 0.30, 1.0);
uniform bool surface_blending = false;
// Opt-in location palette; existing mission and station materials keep their route.
uniform bool homebase_palette = false;
uniform bool quiet_tactical_surface = false;
uniform sampler2D surface_mask : filter_linear, repeat_disable;
uniform vec4 surface_bounds = vec4(0.0,0.0,1.0,1.0);
uniform vec4 world_to_grid = vec4(1.0,0.0,0.0,1.0);
uniform bool rock_strata = false;
uniform float slope_normal_softening = 0.0;
uniform bool paved_surface = false;
uniform bool authored_paving_wear = false;
uniform vec4 wear_service_span = vec4(11.2,10.45,15.0,10.45);
uniform vec4 wear_hall_span = vec4(13.2,8.48,13.2,10.45);
uniform vec4 wear_utility_span = vec4(15.15,10.25,16.1,9.15);
uniform bool marking_surface = false;
uniform bool reference_painted_palette = false;
uniform vec4 reference_clay : source_color = vec4(0.610, 0.382, 0.301, 1.0);
uniform vec4 reference_sand : source_color = vec4(0.683, 0.439, 0.345, 1.0);
uniform vec4 reference_crest : source_color = vec4(0.898, 0.718, 0.490, 1.0);
uniform vec4 reference_rust : source_color = vec4(0.722, 0.396, 0.263, 1.0);
uniform vec4 sediment_color : source_color = vec4(0.73, 0.51, 0.33, 1.0);
// Grafikpass R1: broad wind-laid drifts and rust pans. Low-frequency value and
// hue only, so wide fields stay quiet and no cell lattice is drawn.
uniform float drift_strength : hint_range(0.0, 1.5) = 0.8;
uniform float rock_facet_strength : hint_range(0.0, 1.5) = 1.0;
// Grafikpass R2: narrow sand strips on otherwise firm ground read as a worn
// footpath that wanders inside its hexes. Set by the profile per map.
uniform bool trail_surface = false;
// Direction towards the profile sun (rotation -52/-32). Faces turned away
// from it receive a warm bounce so shaded cliffs keep their stone colour.
uniform vec3 sun_direction_world = vec3(-0.326, 0.788, 0.522);
// Paket A2 (Schaukasten): Staerke des warmen Rueckscheins auf Landschaftswaenden (1 = wie bisher). Nur landscape_mode.
uniform float landscape_wall_bounce : hint_range(0.0, 1.5) = 1.0;
// 1.0 paints roads into the ground; lower when a built road deck covers them.
uniform float road_paint_strength : hint_range(0.0, 1.0) = 1.0;
// Versuch Bodentexturen: tileable ground photos in WORLD space replace the
// computed base colour. The default is OFF, so every material that does not
// get the switch from the art profile keeps the old picture; OFF is exact.
uniform bool ground_tiles_enabled = false;
uniform sampler2D ground_tex_normal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_gravel : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_clay : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_rock : source_color, filter_linear_mipmap, repeat_enable;
const bool GROUND_BASE_OWN_TEXTURE = false;
uniform sampler2D ground_tex_base : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_paving : source_color, filter_linear_mipmap, repeat_enable;
// Grafik 1 (27.11.), nur Einsatz-Stimmung (mission_variation > 0): geschichteter Canyon-Fels (04)
// und helle Sandsteinflecken (05) statt 01 auf Erhoehungen; Sand (07) und der staubige
// Wegrand mit Grauplatten (10). Jede Abfrage steht hinter einer Gewichtsschwelle,
// ein Pixel liest im Regelfall hoechstens drei bis vier Texturen.
uniform sampler2D ground_tex_rock_canyon : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_rock_light : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex_paving_edge : source_color, filter_linear_mipmap, repeat_enable;
// Anteil heller Sandsteinflecken auf Fels (Schwelle des Rauschens: hoeher = weniger Flaeche).
uniform float ground_rock_light_threshold : hint_range(0.0, 1.0) = 0.50;
// Grossflaechiges Farb-/Helligkeitsrauschen (Einsatzkarten). 0 = aus (Vorgabe, Heimatbasis, Editor).
// Wellenlaenge rund 20 bis 45 m; Staerke 1.0 = plus/minus etwa 8 % Helligkeit.
uniform float mission_variation : hint_range(0.0, 2.0) = 0.0;
// Edge length of one texture tile in metres (one field is about 1 m).
uniform float ground_tile_meters : hint_range(1.0, 16.0) = 4.0;
// Paket K1: Kachel 04 an den Klippenwaenden (nur rock_strata, nur mit ground_tiles_enabled).
// Staerke 0 = exakt das bisherige Bild; Kantenlaenge einer Wandkachel in Metern.
uniform float cliff_texture_strength : hint_range(0.0, 1.5) = 0.0;
// The art profile projects its metre-authored repeat length into world units.
uniform float cliff_tile_meters : hint_range(0.5, 16.0) = 3.4896;
// Paket K2: Sandsaum am Wandfuss (nur rock_strata). Der Fuss einer Wand steht im Netz als CUSTOM0
// (x = Hoehe der Fussleiste in Welteinheiten, y = 1 bei Wandnetzen mit Fussangabe). Staerke 0 = Bild wie vorher.
// Hoehe = Saumhoehe in Welteinheiten (0,8 m mal Welteinheiten je Meter).
uniform float cliff_foot_sand_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cliff_foot_sand_height : hint_range(0.0, 1.5) = 0.93056;
// The ONE brightness knob for all ground textures (old ground was about 0.43 luminance).
uniform float ground_tile_brightness : hint_range(0.2, 1.5) = 0.92;
// The base concrete slabs are far paler than the rest; scaled down on its own.
uniform float ground_base_tile_gain : hint_range(0.1, 1.0) = 0.45;
// How much of the old zoom dependent darkening (gravel, cracks, wind ripples) stays on top.
uniform float ground_detail_keep : hint_range(0.0, 1.0) = 0.35;
// Wide soft patches of the variants: patches per metre, coverage thresholds of
// the noise (higher = less area; gravel about a quarter, clay about a tenth) and edge softness.
uniform float ground_patch_scale : hint_range(0.02, 0.5) = 0.11;
uniform float ground_patch_gravel : hint_range(0.0, 1.0) = 0.58;
uniform float ground_patch_clay : hint_range(0.0, 1.0) = 0.70;
uniform float ground_patch_softness : hint_range(0.02, 0.4) = 0.10;
// Paket L1 (Gelaende Stufe 4): Modus "Landschaft" fuer das durchgehende Gelaende-Netz. AUS = Bild wie vorher.
// Das Netz liefert je Punkt COLOR = (Fels 0..1, Schuttfuss 0..1, eben 0..1, Hoehe normiert 0..1)
// und CUSTOM0 = (Fusshoehe der Wand, 1 bei Wand). Fels kommt aus Neigung und Bild "Fels".
uniform bool landscape_mode = false;
uniform vec4 landscape_wall_color : source_color = vec4(0.647, 0.408, 0.278, 1.0);
// Einfacher Helligkeitswert nach Hoehe (Hochflaechen heller); die eigentliche Farbe nach Hoehe ist Paket L2.
uniform float landscape_height_light : hint_range(0.0, 0.6) = 0.20;
// Waagerechte Gesteinsbaender in der Wand (Farbe nach Hoehe), 0 = aus.
uniform float landscape_band_strength : hint_range(0.0, 1.0) = 0.55;
// Anteil der echten Kachelfarbe (Canyon 04, seitlich) in der Wand zusaetzlich zur Helligkeitsmodulation aus K1.
uniform float landscape_wall_texture_mix : hint_range(0.0, 1.0) = 0.35;
// Paket L2 (Gelaende Stufe 4, Licht und Farbe): alles nur mit landscape_mode UND dem jeweiligen Wert > 0;
// 0 = der Punkt ist aus (Bild wie L1). Die Werte setzt FrontierArtProfile.landscape_material().
// 1 Tiefenbilder: Normal-Texturen zu den Kacheln (aus dem Farbbild errechnet, tools/boden_normalen_erzeugen.py)
uniform float l2_normal_strength : hint_range(0.0, 2.0) = 0.0;
uniform sampler2D ground_nrm_normal : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm_gravel : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm_clay : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm_rock_canyon : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm_rock_light : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm_sand : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_nrm_paving : filter_linear_mipmap, repeat_enable;
// 3 Hoehe in der Farbe: Hochflaechen heller und blasser, Senken tiefer rostfarben mit Sand (ersetzt landscape_height_light)
uniform float l2_height_color : hint_range(0.0, 1.5) = 0.0;
// 4 Heller Saum an Oberkanten, dunkler Fuss (aus der Kruemmung im Netz, CUSTOM0.z) und kraeftige Farbbaender in der Wand
uniform float l2_edge_strength : hint_range(0.0, 1.5) = 0.0;
uniform float l2_curvature_scale : hint_range(0.001, 1.0) = 0.06;
uniform float l2_wall_bands : hint_range(0.0, 1.5) = 0.0;
// 5 Wolkenschatten: globaler Wert sb_cloud_shadow (project.godot, Abschnitt shader_globals), siehe l2_cloud_shadow.gdshaderinc
#include "res://shaders/terrain/l2_cloud_shadow.gdshaderinc"
// 6 Uebersicht ruhiger: 0 = Detailansicht, 1 = Uebersicht (ab Kameragroesse 56 weich eingeblendet)
uniform float l2_calm : hint_range(0.0, 1.0) = 0.0;
// 7 Wege als ausgefahrene Erdspuren (weicher Rand, dunklere Spurrillen, weniger Helligkeit)
uniform float l2_road_tracks : hint_range(0.0, 1.5) = 0.0;
// Paket L3 (Regeln sichtbar machen): kleines, blasses Hexgitter und eine dunkle Linie am Fuss gesperrter Kanten, nur mit
// landscape_mode. Staerke 0 = aus. Maske: um gewaehlte Einheiten (l3_focus: x, z in Feldeinheiten, Radius, aktiv) weich
// auslaufend, oder ueberall (l3_global_*). Alles aus Weltkoordinaten, liegt deshalb auf der Landschaft.
uniform float l3_grid_strength : hint_range(0.0, 1.0) = 0.0;
uniform float l3_edge_strength : hint_range(0.0, 1.0) = 0.0;
uniform float l3_global_grid : hint_range(0.0, 1.0) = 0.0;
uniform float l3_global_edges : hint_range(0.0, 1.0) = 0.0;
uniform vec4 l3_focus[4];
uniform float l3_cell_size = 1.0;
uniform sampler2D l3_foot_edges : filter_nearest, repeat_disable;
uniform ivec2 l3_edge_origin = ivec2(0, 0);
uniform ivec2 l3_edge_size = ivec2(1, 1);
const vec2 L3_DIR[6] = vec2[6](vec2(1.0, 0.0), vec2(0.5, -0.8660254), vec2(-0.5, -0.8660254), vec2(-1.0, 0.0), vec2(-0.5, 0.8660254), vec2(0.5, 0.8660254));
const ivec2 L3_NB[6] = ivec2[6](ivec2(1, 0), ivec2(1, -1), ivec2(0, -1), ivec2(-1, 0), ivec2(-1, 1), ivec2(0, 1));
const float L3_FOOT = 0.20;
uniform float l3_pad_dust : hint_range(0.0, 1.5) = 0.0;
// Karten-Grundflaeche 05.12.: Bodenschuerze der Heimatbasis ausserhalb der Karte. Die Oberflaechenmaske wird dort nicht
// gelesen (am Rand festgeklemmt wuerde sie Randfelder als lange Streifen nach aussen ziehen), sondern gilt als reiner Sand.
uniform bool surface_mask_neutral = false;
// Paket L4 (Kulisse): Staubdunst ueber dem Ring hinter dem Kartenrand, nur mit landscape_mode. Abstand in Welteinheiten vom
// Kartenrechteck (l4_haze_rect = x0, z0, x1, z1); l4_haze_range = (Beginn, voll). Staerke 0 = aus. Auf der Karte selbst Abstand 0 = kein Dunst.
uniform vec4 l4_haze_rect = vec4(0.0);
uniform vec3 l4_haze_color : source_color = vec3(0.705, 0.45, 0.362);
uniform vec2 l4_haze_range = vec2(14.0, 62.0);
uniform float l4_haze_strength : hint_range(0.0, 1.0) = 0.0;
// Paket L4n: Nebel des Krieges setzt sich im Ring fort. Ring = "nie gesehen": Farbe und Staerke wie der Nebelton am Kartenrand
// (Staerke 0 = aus), nach aussen auf l4n_fog_far (Anteil der Staerke) abklingend, damit die Form erkennbar bleibt.
uniform vec3 l4n_fog_color : source_color = vec3(0.02, 0.05, 0.06);
uniform float l4n_fog_strength : hint_range(0.0, 1.0) = 0.0;
uniform float l4n_fog_far : hint_range(0.0, 1.0) = 1.0;
uniform float l4n_fog_fade : hint_range(1.0, 200.0) = 40.0;
varying vec3 ground_world_position;
varying vec3 ground_world_normal;
varying float ramp_incline;
varying vec2 cliff_foot_info;
varying vec4 landscape_info;
varying float landscape_curv;
varying float land_apron;
// Paket A2 Stellschraube 3 (Schuttfuss) und 4 (Hochflaeche), nur landscape_mode; 0 = aus.
uniform float a2_apron_strength : hint_range(0.0, 1.5) = 0.0;
uniform vec3 a2_apron_tint = vec3(0.97, 0.90, 0.86);   // Runde 6: Faktor auf den Bodenton (Schutt etwas roeter/dunkler)
uniform float a2_plateau_strength : hint_range(0.0, 1.5) = 0.0;
uniform vec3 a2_plateau_tint = vec3(1.42, 0.92, 0.56);   // Faktor auf die Helligkeit (Zielbild e78953/f9ad65/d37546)
uniform float a2_plateau_brightness = 1.32;   // R8 (R2-R7 1,4): Gesamthelligkeit Richtung Ziel
uniform float a2_crack_cell = 3.6;      // Welteinheiten je Platte (Muster 6 bis 10 Felder: zwei bis drei Platten)
uniform float a2_crack_strength = 0.45;
uniform float a2_wall_calm : hint_range(0.0, 1.0) = 0.0;
uniform float a2_shade_side : hint_range(0.0, 1.0) = 0.0;
uniform float a2_ground_unify : hint_range(0.0, 1.0) = 0.0;
uniform vec3 a2_ground_tint = vec3(0.66, 0.31, 0.16);        // sRGB-Anteile, rostorange (R8: -6 %, Bild war zu hell)
uniform vec3 a2_ground_tint_light = vec3(0.76, 0.40, 0.20);  // goldorange
uniform float a2_ground_luma = 0.18;                        // mittlere Albedo-Helligkeit (linear) der Kacheln

float patch_hash(vec2 p) {
	// Integer lattice hashing keeps shared corners identical after GPU inlining.
	// A sine hash can disagree between equivalent corner expressions and expose
	// the noise lattice as large hard-edged polygons on otherwise flat ground.
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 16777215u) / 16777215.0;
}

float broad_patch(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(patch_hash(i), patch_hash(i + vec2(1.0, 0.0)), u.x),
		mix(patch_hash(i + vec2(0.0, 1.0)), patch_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Paket A2: Zellen fuer Risse. x = Abstand naechster Punkt, y = zweitnaechster, z = Zufallswert der Zelle.
// patch_hash rechnet mit ganzen Zahlen: Zellen um 4096 verschoben, damit keine negativen Gitterwerte entstehen.
vec3 a2_voronoi(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 c = cell + g + vec2(4096.0);
			vec2 o = vec2(patch_hash(c), patch_hash(c + vec2(17.0, 59.0)));
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = patch_hash(c + vec2(91.0, 7.0));
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2), id);
}

float detail_visibility(vec2 p) {
	// Use continuous coordinates: derivatives of fract/floor themselves jump at
	// cell borders. Fade detail before its noise cells become subpixel samples.
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	return 1.0 - smoothstep(0.25, 0.75, footprint);
}

// Signed drift field in map space: positive is pale blown sand, negative is
// the darker scoured pan between drifts. Two octaves, stretched downwind.
float wind_drift(vec2 p) {
	vec2 wind = vec2(p.x * 0.80 + p.y * 0.60, p.y * 0.80 - p.x * 0.60);
	float meander = broad_patch(p * 0.045 + vec2(31.0, 17.0)) - 0.5;
	wind.y += meander * 4.5;
	float long_band = broad_patch(wind * vec2(0.034, 0.170) + vec2(5.3, 9.1));
	float short_band = broad_patch(wind * vec2(0.075, 0.400) + vec2(13.7, 2.9));
	float ripple = broad_patch(wind * vec2(0.170, 0.900) + vec2(long_band * 2.0, 4.4));
	return clamp((long_band * 0.50 + short_band * 0.32 + ripple * 0.18) * 2.6 - 1.3, -1.0, 1.0);
}

// Quarry-stone blocks for cliff faces. Returns x: block tone (-1..1),
// y: joint weight (0..1), z: position inside the block (-1 foot .. 1 crown).
vec3 fracture_facets(vec2 face) {
	vec2 q = face * vec2(1.05, 0.52);
	vec2 cell = floor(q);
	vec2 local = fract(q);
	float nearest = 8.0;
	float second = 8.0;
	float tone = 0.0;
	float rise = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 id = cell + offset;
			vec2 site = offset + vec2(patch_hash(id + vec2(101.0, 57.0)), patch_hash(id + vec2(211.0, 139.0)));
			vec2 delta = site - local;
			float distance = abs(delta.x) * 0.92 + abs(delta.y) * 0.55 + length(delta) * 0.35;
			if (distance < nearest) {
				second = nearest;
				nearest = distance;
				tone = patch_hash(id + vec2(331.0, 419.0));
				rise = -delta.y;
			} else if (distance < second) {
				second = distance;
			}
		}
	}
	float gap = second - nearest;
	float edge = max(fwidth(gap), 0.02);
	return vec3(tone * 2.0 - 1.0, 1.0 - smoothstep(0.03 - edge, 0.10 + edge, gap), clamp(rise * 1.6, -1.0, 1.0));
}

float wheel_mark(vec2 p,vec2 a,vec2 b) {
	vec2 segment=b-a;
	float t=clamp(dot(p-a,segment)/dot(segment,segment),0.0,1.0);
	return (1.0-smoothstep(0.025,0.075,length(p-a-segment*t)))*smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.8,1.0,t));
}

float dusty_shoulder(vec2 p,vec2 a,vec2 b,float width) {
	vec2 segment=b-a;
	float t=dot(p-a,segment)/dot(segment,segment);
	float edge=abs(length(p-a-segment*clamp(t,0.0,1.0))-width*0.46);
	return (1.0-smoothstep(0.02,0.14,edge))*smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.86,1.0,t));
}

// Paket L1: Farbe eines Gesteinsbandes (Faktor auf den Wandton): Rost, Ocker, rotbraun, hellgelb, dunkelrot.
vec3 landscape_band_color(float index) {
	float k = mod(index, 5.0);
	if (k < 0.5) { return vec3(1.0, 1.0, 1.0); }
	if (k < 1.5) { return vec3(1.20, 1.06, 0.78); }
	if (k < 2.5) { return vec3(0.94, 0.86, 0.86); }
	if (k < 3.5) { return vec3(1.30, 1.22, 1.02); }
	return vec3(0.80, 0.64, 0.64);
}

// Paket L1: Felswand der Landschaft (wie der Zweig rock_strata, dazu Baender nach Hoehe).
// Nur in gleichfoermigem Ablauf aufrufen (fracture_facets nutzt fwidth).
vec3 landscape_wall_albedo(vec3 wp, vec3 wn, float region, float patch, float tint_gamma) {
	vec3 base = landscape_wall_color.rgb;
	float value = mix(0.87, 1.12, smoothstep(0.10, 0.88, patch));
	vec3 pigment = mix(base * vec3(0.91, 0.89, 0.91), base * vec3(1.14, 1.10, 1.0), region);
	float layer = broad_patch(vec2(wp.y * 2.1 + region * 0.7, wp.x * 0.17 + wp.z * 0.13));
	value *= mix(0.90, 1.045, layer);
	vec2 face = vec2(wp.x + wp.z * 0.63, wp.y);
	float wash = broad_patch(face * vec2(6.5, 0.65) + vec2(region * 1.5, 0.0));
	float bed = broad_patch(vec2(face.x * 0.72, face.y * 6.0 + patch * 1.8));
	float seams = (1.0 - smoothstep(0.035, 0.11, abs(bed - 0.48))) * smoothstep(0.38, 0.70, broad_patch(face * 2.7));
	// Paket A2 Runde 4: senkrechte Waschstreifen (wash) wirkten als "Vorhang" - mit a2_wall_calm fast aus.
	float a2_wash_k = 1.0 - 0.85 * a2_wall_calm;
	value *= 1.0 - (seams * 0.065 + smoothstep(0.60, 0.84, wash) * 0.055 * a2_wash_k);
	pigment = mix(pigment, base * vec3(1.17, 1.06, 0.97), smoothstep(0.46, 0.74, wash) * 0.17 * a2_wash_k);
	float band_t = wp.y * 2.4 + (broad_patch(wp.xz * 0.45 + vec2(3.0, 8.0)) - 0.5) * 0.8;
	float band_i = floor(band_t);
	vec3 band = mix(landscape_band_color(band_i), landscape_band_color(band_i + 1.0), smoothstep(0.78, 1.0, fract(band_t)));
	pigment *= mix(vec3(1.0), pow(band, vec3(tint_gamma)), landscape_band_strength);
	float along = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	// Paket A2 Runde 4: mit a2_wall_calm Bloecke breiter als hoch (waagerecht gelagert) und Fugen/Facetten schwach -
	// die hohen schmalen Zellen mit dunklen Fugen lasen sich als senkrechte Streifen.
	vec2 a2_fs = mix(vec2(1.6), vec2(0.7, 2.2), a2_wall_calm);
	float a2_fk = 1.0 - 0.9 * a2_wall_calm;   // Runde 6: 0,7 -> 0,9 (senkrechte Streifen weiter raus)
	vec3 facets = fracture_facets(vec2(along, wp.y) * a2_fs + vec2(region * 0.6, 0.0));
	value *= pow(1.0 + facets.x * 0.13 * rock_facet_strength * a2_fk, tint_gamma);
	// Fugen schwaecher als an den alten Wandflaechen: auf der gekruemmten Landschaftswand wirkten sie wie dunkle Adern.
	value *= pow(1.0 - facets.y * 0.14 * rock_facet_strength * a2_fk, tint_gamma);
	value *= pow(1.0 + facets.z * 0.11 * rock_facet_strength * (1.0 - facets.y) * a2_fk, tint_gamma);
	pigment = mix(pigment, pigment * pow(vec3(0.86, 0.74, 0.78), vec3(tint_gamma)), facets.y * 0.28 * rock_facet_strength * a2_fk);
	return pigment * value;
}

// Paket L2: kraeftige Gesteinsbaender (Faktor auf den Wandton): rostrot, ocker, dunkelrot, hellgelb, lachs, braunrot.
vec3 l2_band_color(float index) {
	float k = floor(patch_hash(vec2(index, 17.0)) * 6.0);
	if (k < 0.5) { return vec3(1.08, 0.78, 0.68); }
	if (k < 1.5) { return vec3(1.12, 1.00, 0.70); }
	if (k < 2.5) { return vec3(0.66, 0.46, 0.44); }
	if (k < 3.5) { return vec3(1.20, 1.12, 0.88); }
	if (k < 4.5) { return vec3(1.06, 0.90, 0.80); }
	return vec3(0.84, 0.60, 0.54);
}

// Paket A2: Sandstein-Baender (Faktoren auf die Wandfarbe; Zielbild Wand 954626, Baender gelb/rot/braun/hellbraun).
// Runde 6: kraeftiger und unterscheidbarer als Runde 4 (dort zu einheitlich), weniger grell als Runde 2.
vec3 a2_band_color(float index) {
	float k = floor(patch_hash(vec2(index, 23.0)) * 6.0);
	// Runde 8: braeunlich-orange, weniger Rot/Dunkelrot (R6/R7 rostrot 1,02/0,66/0,52 und rot 0,92/0,60/0,46).
	if (k < 0.5) { return vec3(1.18, 1.04, 0.74); }   // gelb-ocker
	if (k < 1.5) { return vec3(1.04, 0.80, 0.62); }   // orange-braun
	if (k < 2.5) { return vec3(0.84, 0.66, 0.54); }   // braun
	if (k < 3.5) { return vec3(1.14, 0.96, 0.80); }   // hellbraun
	if (k < 4.5) { return vec3(0.98, 0.74, 0.58); }   // rostbraun
	return vec3(1.08, 0.88, 0.66);                     // ocker
}

vec2 l2_normal_xy(sampler2D t, vec2 uv, vec2 dx, vec2 dy) {
	return textureGrad(t, uv, dx, dy).xy * 2.0 - 1.0;
}

// Paket L3: Feld (q, r) unter einem Punkt der Ebene (Feldeinheiten) und dessen Mitte.
ivec2 l3_cell_of(vec2 pp, out vec2 centre) {
	float rr = pp.y / 0.8660254;
	vec3 cube = vec3(pp.x - 0.5 * rr, -pp.x - 0.5 * rr, rr);
	vec3 rnd = round(cube);
	vec3 err = abs(rnd - cube);
	if (err.x > err.y && err.x > err.z) {
		rnd.x = -rnd.y - rnd.z;
	} else if (err.y > err.z) {
		rnd.y = -rnd.x - rnd.z;
	} else {
		rnd.z = -rnd.x - rnd.y;
	}
	centre = vec2(rnd.x + 0.5 * rnd.z, 0.8660254 * rnd.z);
	return ivec2(int(rnd.x), int(rnd.z));
}

void vertex() {
	landscape_curv = CUSTOM0.z;
	ramp_incline = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), slope_normal_softening));
	ground_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	cliff_foot_info = CUSTOM0.xy;
	landscape_info = COLOR;
	// Paket A2: Schuttfuss steht im Landschaftsnetz als 2 + Wert; andere Netze (kein vierter Wert) lesen 0.
	land_apron = (landscape_mode && CUSTOM0.w >= 1.5) ? clamp(CUSTOM0.w - 2.0, 0.0, 1.0) : 0.0;
}

void fragment() {
	if (marking_surface) {
		float wear_area = broad_patch(ground_world_position.xz * 5.5 + vec2(3.1, 8.7));
		float chip = broad_patch(ground_world_position.xz * 95.0);
		if (wear_area > 0.45 && chip > mix(0.82, 0.45, wear_area)) { discard; }
	}
	// Bodentexturen: what the old code computes anyway is only recorded here
	// (darkening factor and the road / rock / water weights); nothing old changes.
	float tile_detail = 1.0;
	float tile_road = 0.0;
	float tile_rock = 0.0;
	float tile_water = 0.0;
	float tile_sand = 0.0;
	// Paket L4: Abstand ausserhalb des Kartenrechtecks (Welteinheiten); 0 auf der Karte. Fuer Dunst und fuer die Wege-/Fels-/Sandmaske.
	float l4_out = 0.0;
	if (landscape_mode && l4_haze_strength > 0.0) {
		vec2 l4_q = ground_world_position.xz;
		vec2 l4_d0 = max(max(l4_haze_rect.xy - l4_q, l4_q - l4_haze_rect.zw), vec2(0.0));
		l4_out = length(l4_d0);
	}
	float land_rut = 0.0;
	vec2 land_nm = vec2(0.0);
	// Authored tints are sRGB ratios; a linear target needs the matching power.
	float tint_gamma = OUTPUT_IS_SRGB ? 1.0 : 2.2;
	float drift_mask = paved_surface ? 0.30 : 1.0;
	// Continuous world coordinates keep the same broad paint patches across tile seams.
	float patch = broad_patch(ground_world_position.xz * 0.40);
	float region = broad_patch(ground_world_position.xz * 0.13 + vec2(12.1, 4.8));
	float grit = mix(0.5, broad_patch(ground_world_position.xz * 18.0), detail_visibility(ground_world_position.xz * 18.0));
	float sediment = broad_patch(ground_world_position.xz * 1.6 + vec2(region * 3.0, patch));
	float value = mix(0.87, 1.12, smoothstep(0.10, 0.88, patch));
	if (slope_normal_softening > 0.0) {
		// A broad, quiet value change makes the actual grade readable at play distance.
		// No extra texture, geometry, or gameplay classification is introduced.
		value *= 1.0 - 0.18 * smoothstep(0.05, 0.32, ramp_incline);
	}
	vec3 pigment = mix(base_color.rgb * vec3(0.91, 0.89, 0.91), base_color.rgb * vec3(1.14, 1.10, 1.0), region);
	value *= mix(0.97, 1.025, grit);
	// Soft sediment fields break up the flat paint without drawing a square/hex grid.
	value *= mix(0.94, 1.035, smoothstep(0.20, 0.80, sediment));
	if (rock_strata) {
		// Broken broad pigment beds support the mesh, without regular ring stripes.
		float layer = broad_patch(vec2(ground_world_position.y * 2.1 + region * 0.7,
			ground_world_position.x * 0.17 + ground_world_position.z * 0.13));
		value *= mix(0.90, 1.045, layer);
		// Warped, discontinuous beds and short vertical wash marks: the fine scale
		// follows the cliff rather than drawing uniform rings around every block.
		vec2 face = vec2(ground_world_position.x + ground_world_position.z * 0.63,
			ground_world_position.y);
		float wash = broad_patch(face * vec2(6.5, 0.65) + vec2(region * 1.5, 0.0));
		float bed = broad_patch(vec2(face.x * 0.72, face.y * 6.0 + patch * 1.8));
		float seams = (1.0 - smoothstep(0.035, 0.11, abs(bed - 0.48)))
			* smoothstep(0.38, 0.70, broad_patch(face * 2.7));
		float exposed = smoothstep(0.40, 0.88, ground_world_normal.y);
		value *= 1.0 - (seams * 0.065 + smoothstep(0.60, 0.84, wash) * 0.055) * (1.0 - exposed);
		pigment = mix(pigment, base_color.rgb * vec3(1.28, 1.20, 1.09),
			exposed * (0.12 + 0.22 * broad_patch(ground_world_position.xz * 2.5)));
		pigment = mix(pigment, base_color.rgb * vec3(1.17, 1.06, 0.97),
			smoothstep(0.46, 0.74, wash) * 0.17 * (1.0 - exposed));
		// Grafikpass R1: jointed fracture blocks on the walls (selected cliff
		// variant), a shaded foot and a sun-bleached crown. Geometry is unchanged.
		float wall = (1.0 - exposed) * rock_facet_strength;
		float along = abs(ground_world_normal.x) > abs(ground_world_normal.z) ? ground_world_position.z : ground_world_position.x;
		vec3 facets = fracture_facets(vec2(along, ground_world_position.y) * 1.6 + vec2(region * 0.6, 0.0));
		value *= pow(1.0 + facets.x * 0.13 * wall, tint_gamma);
		value *= pow(1.0 - facets.y * 0.30 * wall, tint_gamma);
		// Each block catches light on its upper edge and shades towards its
		// foot: chunky quarried stone instead of a flat printed crack pattern.
		value *= pow(1.0 + facets.z * 0.11 * wall * (1.0 - facets.y), tint_gamma);
		float foot = 1.0 - smoothstep(-0.05, 0.85, ground_world_position.y);
		value *= pow(1.0 - foot * 0.20 * wall, tint_gamma);
		pigment = mix(pigment, pigment * pow(vec3(0.86, 0.74, 0.78), vec3(tint_gamma)), facets.y * 0.55 * wall);
		float crown = exposed * rock_facet_strength;
		pigment = mix(pigment, pigment * pow(vec3(1.10, 1.09, 1.03), vec3(tint_gamma)), crown * 0.75);
	} else {
		// Broad brush-like silt fans with a consistent wind direction. Wide quiet
		// fields remain; only selected deposits receive small dark crust fragments.
		vec2 p = ground_world_position.xz;
		vec2 flow = vec2(p.x * 0.90 + p.y * 0.43, p.y * 0.90 - p.x * 0.43);
		float stroke = broad_patch(flow * vec2(0.85, 1.6) + vec2(region * 1.2, patch * 1.4));
		float deposit = smoothstep(0.48, 0.78, broad_patch(p * 0.80 + vec2(7.2, 1.4)));
		float crust = smoothstep(0.55, 0.82, broad_patch(p * 9.0 + vec2(stroke * 0.45, 0.0))) * detail_visibility(p * 9.0);
		float silt = deposit * smoothstep(0.28, 0.70, stroke);
		pigment = mix(pigment, base_color.rgb * vec3(1.40, 1.29, 1.12), silt * 0.50);
		value *= 1.0 - deposit * crust * (paved_surface && !surface_blending ? 0.025 : 0.06);
		value *= mix(0.94, 1.04, stroke);
	}
	if (paved_surface && !surface_blending) {
		if (authored_paving_wear) {
			float wheels=max(wheel_mark(ground_world_position.xz,wear_hall_span.xy+vec2(-0.28,0.0),wear_hall_span.zw+vec2(-0.28,0.0)),wheel_mark(ground_world_position.xz,wear_hall_span.xy+vec2(0.28,0.0),wear_hall_span.zw+vec2(0.28,0.0)));
			value*=1.0-wheels*0.18;
		}
		// Scuffed aggregate and dusty, broad paint loss. No regular tile lattice.
		float scuff = smoothstep(0.46, 0.72, broad_patch(ground_world_position.xz * 3.7));
		float worn = smoothstep(0.42, 0.75, sediment) * scuff;
		pigment = mix(pigment, base_color.rgb * vec3(1.24, 1.18, 1.04), worn * 0.58);
		value *= mix(0.90, 1.045, mix(0.5, broad_patch(ground_world_position.xz * 11.0), detail_visibility(ground_world_position.xz * 11.0)));
		// Local deposits on quiet straight approach spans soften selected road
		// shoulders without a second coplanar overlay or a universal orange border.
		vec2 p=ground_world_position.xz;
		float shoulder=authored_paving_wear?dusty_shoulder(p,wear_service_span.xy,wear_service_span.zw,1.04):0.0;
		shoulder=max(shoulder,authored_paving_wear?dusty_shoulder(p,wear_hall_span.xy,wear_hall_span.zw,0.84):0.0);
		shoulder=max(shoulder,authored_paving_wear?dusty_shoulder(p,wear_utility_span.xy,wear_utility_span.zw,0.64):0.0);
		float broken_deposit=shoulder*smoothstep(0.40,0.80,broad_patch(p*7.0+vec2(patch,region)));
		pigment=mix(pigment,sediment_color.rgb,broken_deposit*0.30);
	}
	if (surface_blending && !rock_strata && !marking_surface) {
		// One map-space paint field spans every mesh. A hex can contain sand,
		// a feathered shoulder and road; hex outlines remain a separate overlay.
		vec2 p = ground_world_position.xz;
		vec2 grid = vec2(dot(p,world_to_grid.xy),dot(p,world_to_grid.zw));
		vec2 warp = vec2(broad_patch(p*2.2),broad_patch(p*2.2+vec2(8.0,3.0)))-0.5;
		vec2 uv = (grid+warp*0.18-surface_bounds.xy+0.5)/surface_bounds.zw;
		vec4 weights = surface_mask_neutral ? vec4(0.0, 0.0, 1.0, 0.0) : texture(surface_mask,uv);
		if (homebase_palette) {
			// Karten-Grundflaeche 05.12.: Die Heimatbasis zeigt ihre Wege als gebaute Pfade (Strichmarkierung, Decks).
			// Ihre gespeicherten Strassenfelder (ein Kreuz entlang der schraegen r-Achse) bleiben Kartenwahrheit, malen aber nichts.
			weights.r = 0.0;
		}
		if (l4_out > 0.0) {
			// Paket L4: ausserhalb der Karte keine Wege, kein Fels, kein Sand aus der Randkachel (die Maske wuerde sonst nach aussen gestreckt).
			weights *= 1.0 - smoothstep(0.0, 3.0, l4_out);
		}
		// A built road deck cannot follow a graded ramp, so the ramp itself keeps
		// full paint and takes the asphalt tone of the deck it connects.
		float graded = smoothstep(0.04, 0.14, ramp_incline);
		// Paket L2 Punkt 7: in der Landschaft weicherer Wegrand (breiterer Uebergang), Spurrillen als zwei Linien beidseits der Mitte.
		bool l2_tracks = landscape_mode && l2_road_tracks > 0.0;
		float road_edge_lo = l2_tracks ? mix(0.12, 0.02, min(l2_road_tracks, 1.0)) : 0.12;
		float road_edge_hi = l2_tracks ? mix(0.85, 1.0, min(l2_road_tracks, 1.0)) : 0.85;
		float road = smoothstep(road_edge_lo,road_edge_hi,weights.r) * mix(road_paint_strength, 1.0, graded);
		if (l2_tracks) {
			float rut_line = 1.0 - smoothstep(0.045, 0.15, abs(weights.r - 0.80));
			float rut_broken = smoothstep(0.22, 0.58, broad_patch(p * 2.1 + vec2(3.0, 9.0)));
			land_rut = rut_line * rut_broken * smoothstep(0.08, 0.5, weights.r) * mix(road_paint_strength, 1.0, graded);
		}
		float rock = smoothstep(0.05,0.95,weights.g);
		float sand = clamp(weights.b+(broad_patch(p*0.21)-0.5)*0.42,0.0,1.0);
		tile_road = road;
		tile_rock = rock;
		tile_water = weights.a;
		float trail = 0.0;
		if (trail_surface) {
			// A second, slowly meandering lookup lets the worn line drift off
			// the cell centres; a firm core with a loose, broken verge.
			vec2 meander = vec2(broad_patch(p*0.50+vec2(17.0,3.0)),broad_patch(p*0.50+vec2(2.0,29.0)))-0.5;
			vec2 trail_uv = (grid+meander*0.80+warp*0.22-surface_bounds.xy+0.5)/surface_bounds.zw;
			float worn = texture(surface_mask,trail_uv).b;
			worn *= 1.0 - smoothstep(0.0, 3.0, l4_out);
			float core = smoothstep(0.40,0.66,worn);
			float verge = smoothstep(0.14,0.44,worn)*(1.0-core);
			trail = core;
			// A footpath is compacted earth, not a bright sand road: stay closer
			// to the surrounding ground than a full sand field.
			sand = clamp(core*0.62+verge*smoothstep(0.35,0.75,broad_patch(p*2.3+vec2(5.0,1.0)))*0.30,0.0,1.0);
		}
		// Sand-Gewicht fuer die Sandtextur (07): ohne Strasse und Wasser; bei Wegspuren
		// ist `sand` oben schon auf den schmalen Pfad zurueckgenommen.
		tile_sand = sand * (1.0 - road) * (1.0 - clamp(weights.a, 0.0, 1.0));
		vec3 earth = mix(vec3(0.65,0.36,0.25),vec3(0.81,0.54,0.34),sand);
		earth = mix(earth,vec3(0.62,0.38,0.30),rock*0.65);
		// Dust remains at the irregular road shoulder and in small worn patches.
		float road_wear = broad_patch(p*4.0)*0.16;
		// Blown dust thins the paving irregularly instead of a clean painted band.
		float road_dust = smoothstep(0.50,0.82,broad_patch(p*0.75+vec2(3.3,8.8)))*0.38;
		vec3 paving = mix(vec3(0.50,0.475,0.40), vec3(0.295,0.305,0.32), graded * step(road_paint_strength, 0.99));
		earth = mix(earth,paving,road*(1.0-road_wear)*(1.0-road_dust*(1.0-graded)));
		earth = mix(earth,vec3(0.25,0.45,0.50),weights.a);
		drift_mask = clamp(1.0 - road * 0.72 - weights.a - trail * 0.35, 0.0, 1.0);
		if (trail_surface) {
			// Trodden centre: paler and finer, with scuffed darker flecks.
			earth *= 1.0-trail*0.045*smoothstep(0.55,0.80,broad_patch(p*5.5+vec2(1.0,9.0)));
		}
		if (homebase_palette) {
			// Muted rust and dusty compacted soil share the existing rock family.
			// Saved surface weights still describe exactly the same cells.
			// The base uses built paths, not a paint map of road/sand tiles.
			// Gentle continuous sediment remains independent of tile boundaries.
			earth = mix(vec3(0.57,0.315,0.21),vec3(0.62,0.36,0.235),region);
			earth = mix(earth,vec3(0.25,0.45,0.50),weights.a);
			value = mix(0.95,1.045,smoothstep(0.10,0.88,patch));
		}
		// Several scales of world-space sand, broken crust and sparse gravel.
		// Anti-aliased grains stay quiet in overview, rather than stippling every hex.
		float gravel_zone=smoothstep(0.48,0.76,broad_patch(p*0.53+vec2(4.3,7.1)));
		vec2 grain_cell=floor(p*7.0);
		vec2 grain_local=fract(p*7.0)-0.5;
		vec2 grain_offset=(vec2(patch_hash(grain_cell),patch_hash(grain_cell+vec2(23.0,71.0)))-0.5)*0.42;
		float grain_distance=length(grain_local-grain_offset);
		float grain_footprint=max(length(dFdx(p*7.0)),length(dFdy(p*7.0)));
		float grain_edge=max(grain_footprint*0.65,0.035);
		// A grain's diameter is only 0.3 cells: stop drawing distinct grains
		// once that diameter no longer covers even one screen pixel.
		float grain_visibility=1.0-smoothstep(0.12,0.4,grain_footprint);
		float pebble=(1.0-smoothstep(0.15-grain_edge,0.15+grain_edge,grain_distance))*gravel_zone*grain_visibility;
		float crust_zone=smoothstep(0.45,0.72,broad_patch(p*0.85+vec2(6.7,2.1)))*(homebase_palette ? 1.0 : 1.0-road);
		float crack_field=abs(broad_patch(p*2.6+warp)-0.51);
		float crack_edge=max(fwidth(crack_field),0.009);
		float fissure=(1.0-smoothstep(0.018-crack_edge,0.045+crack_edge,crack_field))*crust_zone;
		float shoulder=homebase_palette ? 0.0 : (1.0-smoothstep(0.025,0.11,abs(weights.r-0.62)))*broad_patch(p*3.0);
		float detail_strength=quiet_tactical_surface ? 0.24 : 1.0;
		if (quiet_tactical_surface) {
			// Isolated crust and gravel fields; the wide ground between them stays plain.
			crust_zone*=smoothstep(0.58,0.80,broad_patch(p*0.19+vec2(2.4,11.3)));
			pebble*=smoothstep(0.55,0.78,broad_patch(p*0.23+vec2(9.9,4.2)));
			fissure=(1.0-smoothstep(0.018-crack_edge,0.045+crack_edge,crack_field))*crust_zone;
		}
		earth*=1.0-(fissure*(homebase_palette ? 0.055 : 0.14)+shoulder*0.09)*detail_strength;
		earth=mix(earth,earth*vec3(0.79,0.83,0.86),pebble*(homebase_palette ? 0.22 : 0.38)*detail_strength);
		tile_detail*=(1.0-(fissure*(homebase_palette ? 0.055 : 0.14)+shoulder*0.09)*detail_strength)*(1.0-pebble*(homebase_palette ? 0.22 : 0.38)*detail_strength*0.17);
		if (quiet_tactical_surface) { value=mix(0.975,1.025,patch); }
		// These authored palette literals are sRGB in every location. Only a
		// linear renderer needs decoding; double decoding made missions red/black.
		pigment = OUTPUT_IS_SRGB ? earth : pow(earth,vec3(2.2));
		float relief=(pebble*0.012-fissure*0.006+broad_patch(p*16.0)*0.003*detail_visibility(p*16.0))*detail_strength;
		vec3 surface_dx=dFdx(ground_world_position);
		vec3 surface_dy=dFdy(ground_world_position);
		vec3 cross_x=cross(surface_dy,ground_world_normal);
		vec3 cross_y=cross(ground_world_normal,surface_dx);
		float determinant=dot(surface_dx,cross_x);
		vec3 gradient=(dFdx(relief)*cross_x+dFdy(relief)*cross_y)/max(abs(determinant),0.000001)*sign(determinant);
		vec3 detailed_normal=normalize(ground_world_normal-gradient*0.65);
		NORMAL=normalize((VIEW_MATRIX*vec4(detailed_normal,0.0)).xyz);
	}
	if (quiet_tactical_surface && !rock_strata && !surface_blending && !marking_surface) {
		pigment=mix(pigment,base_color.rgb,0.85);
		value=mix(0.98,1.02,patch);
	}
	if (quiet_tactical_surface && !rock_strata && slope_normal_softening>0.0) {
		// Keep the actual incline readable after suppressing incidental noise.
		value*=1.0-0.18*smoothstep(0.05,0.32,ramp_incline);
	}
	if (!rock_strata && !marking_surface && drift_strength > 0.0) {
		float drift = wind_drift(ground_world_position.xz);
		float pale = smoothstep(0.05, 0.55, drift) * drift_strength * drift_mask;
		float pan = smoothstep(0.05, 0.55, -drift) * drift_strength * drift_mask;
		// The plain field sits a little deeper and redder, so blown sand can
		// read as lighter without bleaching the whole map.
		pigment = mix(pigment, pigment * pow(vec3(0.90, 0.865, 0.835), vec3(tint_gamma)), min(drift_strength, 1.0) * drift_mask);
		pigment = mix(pigment, pigment * pow(vec3(1.13, 1.19, 1.17), vec3(tint_gamma)), pale * 0.90);
		pigment = mix(pigment, pigment * pow(vec3(0.86, 0.78, 0.76), vec3(tint_gamma)), pan * 0.68);
		// Close range only: faint wind ripples across the drift direction. They
		// fade out before the tactical overview, where the broad bands carry.
		vec2 ripple_p = ground_world_position.xz;
		vec2 ripple_wind = vec2(ripple_p.x * 0.80 + ripple_p.y * 0.60, ripple_p.y * 0.80 - ripple_p.x * 0.60);
		float ripple = broad_patch(ripple_wind * vec2(0.55, 2.6) + vec2(drift * 1.5, 7.7)) - 0.5;
		float mottle = broad_patch(ripple_p * 0.9 + vec2(41.0, 3.0)) - 0.5;
		float near = detail_visibility(ripple_p * 4.0) * drift_strength * drift_mask;
		pigment *= pow(1.0 + (ripple * 0.085 + mottle * 0.07) * near, tint_gamma);
		tile_detail *= pow(1.0 + (ripple * 0.085 + mottle * 0.07) * near, tint_gamma);
	}
	vec3 old_albedo = pigment * value;
	vec3 final_albedo = old_albedo;
	if (ground_tiles_enabled && !marking_surface) {
		// World-space tiling: hex borders never become texture borders. Gradients
		// are taken once, so every lookup below may sit inside a branch.
		vec2 tile_uv = ground_world_position.xz / ground_tile_meters;
		// Paket L2 Punkt 6: in der Uebersicht (l2_calm > 0) weichere Mip-Stufe = ruhige Farbflaeche statt Kleinmuster.
		float l2_calm_scale = landscape_mode ? mix(1.0, 24.0, l2_calm) : 1.0;
		vec2 tile_dx = dFdx(tile_uv) * l2_calm_scale;
		vec2 tile_dy = dFdy(tile_uv) * l2_calm_scale;
		bool l2_nm_on = landscape_mode && l2_normal_strength > 0.0 && l2_calm < 0.98;
		vec3 tile_color;
		// Heimatbasis hat keine eigene Bodentextur mehr (Spielerwunsch 25.11.): Normalboden wie die Einsatzkarten.
		if (GROUND_BASE_OWN_TEXTURE && homebase_palette) {
			tile_color = textureGrad(ground_tex_base, tile_uv, tile_dx, tile_dy).rgb * ground_base_tile_gain;
		} else {
			tile_color = textureGrad(ground_tex_normal, tile_uv, tile_dx, tile_dy).rgb;
			// Fixed, slow world noise: patches over several fields, soft edges.
			vec2 pw = ground_world_position.xz * ground_patch_scale;
			float gravel_w = smoothstep(ground_patch_gravel, ground_patch_gravel + ground_patch_softness, broad_patch(pw + vec2(61.0, 23.0)));
			float clay_w = smoothstep(ground_patch_clay, ground_patch_clay + ground_patch_softness, broad_patch(pw * 1.3 + vec2(7.0, 91.0)));
			if (landscape_mode) {
				// Paket L2 Punkt 6: ruhige Uebersicht, die Kachelvarianten (Kies, Lehm) laufen mit zunehmender Kamerahoehe aus.
				gravel_w *= 1.0 - 0.85 * l2_calm;
				clay_w *= 1.0 - 0.85 * l2_calm;
			}
			if (l2_nm_on) {
				land_nm = l2_normal_xy(ground_nrm_normal, tile_uv, tile_dx, tile_dy);
			}
			if (gravel_w > 0.001) {
				tile_color = mix(tile_color, textureGrad(ground_tex_gravel, tile_uv, tile_dx, tile_dy).rgb, gravel_w);
				if (l2_nm_on) {
					land_nm = mix(land_nm, l2_normal_xy(ground_nrm_gravel, tile_uv, tile_dx, tile_dy), gravel_w);
				}
			}
			if (clay_w > 0.001) {
				tile_color = mix(tile_color, textureGrad(ground_tex_clay, tile_uv, tile_dx, tile_dy).rgb, clay_w);
				if (l2_nm_on) {
					land_nm = mix(land_nm, l2_normal_xy(ground_nrm_clay, tile_uv, tile_dx, tile_dy), clay_w);
				}
			}
		}
		// Grafik 1: die neuen Kacheln gehoeren zur Einsatz-Stimmung (mission_variation > 0);
		// Heimatbasis und Editor behalten genau ihr bisheriges Bild.
		bool mission_tiles = mission_variation > 0.0;
		if (mission_tiles && tile_sand > 0.02) {
			tile_color = mix(tile_color, textureGrad(ground_tex_sand, tile_uv, tile_dx, tile_dy).rgb, clamp(tile_sand * 0.85, 0.0, 1.0));
			if (l2_nm_on) {
				land_nm = mix(land_nm, l2_normal_xy(ground_nrm_sand, tile_uv, tile_dx, tile_dy), clamp(tile_sand * 0.85, 0.0, 1.0));
			}
		}
		float paving_w = (paved_surface && !surface_blending) ? 1.0 : clamp(tile_road, 0.0, 1.0);
		if (paving_w > 0.001) {
			vec3 paving_color = textureGrad(ground_tex_paving, tile_uv, tile_dx, tile_dy).rgb;
			if (landscape_mode && l2_road_tracks > 0.0) {
				// Paket L2 Punkt 7: Weg = festgefahrene Erde statt heller Platten: waermer, dunkler, weniger Helligkeit.
				paving_color = mix(paving_color, paving_color * vec3(1.16, 0.84, 0.66) * 0.80, min(l2_road_tracks, 1.0));
			}
			if (l2_nm_on) {
				land_nm = mix(land_nm, l2_normal_xy(ground_nrm_paving, tile_uv, tile_dx, tile_dy), paving_w);
			}
			// Staubiger Wegrand mit Grauplatten (10) nur im Uebergang Boden/Strasse.
			float road_edge = (mission_tiles && !(paved_surface && !surface_blending)) ? clamp(4.0 * paving_w * (1.0 - paving_w), 0.0, 1.0) : 0.0;
			if (road_edge > 0.03) {
				paving_color = mix(paving_color, textureGrad(ground_tex_paving_edge, tile_uv, tile_dx, tile_dy).rgb, road_edge * 0.8);
			}
			tile_color = mix(tile_color, paving_color, paving_w);
		}
		float rock_w = rock_strata ? smoothstep(0.40, 0.88, ground_world_normal.y) : clamp(tile_rock, 0.0, 1.0) * 0.85;
		if (rock_w > 0.001) {
			vec3 rock_color;
			if (mission_tiles) {
				// Erhoehungen: geschichteter Canyon-Fels, dazu helle Sandsteinflecken statt dunkler Platten.
				rock_color = textureGrad(ground_tex_rock_canyon, tile_uv, tile_dx, tile_dy).rgb;
				float light_w = smoothstep(ground_rock_light_threshold, ground_rock_light_threshold + 0.18, broad_patch(ground_world_position.xz * 0.085 + vec2(23.0, 47.0)));
				if (light_w > 0.01) {
					rock_color = mix(rock_color, textureGrad(ground_tex_rock_light, tile_uv, tile_dx, tile_dy).rgb, light_w);
				}
				if (l2_nm_on) {
					vec2 rock_nm = l2_normal_xy(ground_nrm_rock_canyon, tile_uv, tile_dx, tile_dy);
					if (light_w > 0.01) {
						rock_nm = mix(rock_nm, l2_normal_xy(ground_nrm_rock_light, tile_uv, tile_dx, tile_dy), light_w);
					}
					land_nm = mix(land_nm, rock_nm, rock_w);
				}
			} else {
				rock_color = textureGrad(ground_tex_rock, tile_uv, tile_dx, tile_dy).rgb;
			}
			tile_color = mix(tile_color, rock_color, rock_w);
		}
		float slope_keep = slope_normal_softening > 0.0 ? 1.0 - 0.18 * smoothstep(0.05, 0.32, ramp_incline) : 1.0;
		float detail_keep_used = landscape_mode ? ground_detail_keep * (1.0 - l2_calm) : ground_detail_keep;
		vec3 tiled_albedo = tile_color * ground_tile_brightness * slope_keep * mix(1.0, tile_detail, detail_keep_used);
		// Cliff walls and water keep their old colour; only the flat tops take the texture.
		float tiled_amount = rock_strata ? rock_w : 1.0 - clamp(tile_water, 0.0, 1.0);
		final_albedo = mix(old_albedo, tiled_albedo, tiled_amount);
		if (rock_strata && cliff_texture_strength > 0.0) {
			// Klippenwand (Paket K1): die Kachel 04 liegt seitlich an der Wand, ohne neue
			// Textur und ohne Dreiecke. Zwei Weltebenen (zy und xy), nach der Wandrichtung
			// gewichtet; keine Oberseite, die Hochflaeche hat ihre eigene Kachel.
			// Die Kachel wirkt nur als Helligkeitsmodulation um den vorhandenen Felston
			// herum (Verhaeltnis zur mittleren Helligkeit 0,186 der Kachel), so bleiben
			// Rostfarbe, Schichtung, Fussdunkelung und Rueckschein erhalten.
			// Gradienten ausserhalb jeder Verzweigung: ableitbar in einheitlichem Ablauf.
			vec2 cliff_uv_zy = vec2(ground_world_position.z, ground_world_position.y) / cliff_tile_meters;
			vec2 cliff_uv_xy = vec2(ground_world_position.x, ground_world_position.y) / cliff_tile_meters;
			vec2 cliff_zy_dx = dFdx(cliff_uv_zy);
			vec2 cliff_zy_dy = dFdy(cliff_uv_zy);
			vec2 cliff_xy_dx = dFdx(cliff_uv_xy);
			vec2 cliff_xy_dy = dFdy(cliff_uv_xy);
			float cliff_w = (1.0 - rock_w) * cliff_texture_strength;
			if (cliff_w > 0.001) {
				vec3 cn = normalize(ground_world_normal);
				float wx = pow(abs(cn.x), 4.0);
				float wz = pow(abs(cn.z), 4.0);
				float wsum = max(wx + wz, 0.0001);
				wx /= wsum;
				wz /= wsum;
				float use_zy = step(0.02, wx);
				float use_xy = step(0.02, wz);
				vec3 cliff_tex = vec3(0.0);
				if (use_zy > 0.5) {
					cliff_tex += textureGrad(ground_tex_rock_canyon, cliff_uv_zy, cliff_zy_dx, cliff_zy_dy).rgb * wx;
				}
				if (use_xy > 0.5) {
					cliff_tex += textureGrad(ground_tex_rock_canyon, cliff_uv_xy, cliff_xy_dx, cliff_xy_dy).rgb * wz;
				}
				cliff_tex /= max(wx * use_zy + wz * use_xy, 0.0001);
				float cliff_lum = dot(cliff_tex, vec3(0.2126, 0.7152, 0.0722));
				float cliff_mod = clamp(cliff_lum / 0.186, 0.40, 1.80);
				final_albedo *= mix(1.0, cliff_mod, cliff_w);
			}
		}
	}
	if (mission_variation > 0.0 && !marking_surface) {
		// Grossflaechiges Rauschen (Wellenlaenge ~20 bis 45 m, Weltkoordinaten, daher ohne
		// Kachel- oder Hexnaht): bricht das Kachelmuster in der Uebersicht. Nur Helligkeit
		// und ein leichter Farbstich; drei weiche Werte-Rauschen, keine Texturabfrage.
		vec2 vw = ground_world_position.xz;
		float vn_a = broad_patch(vw * 0.034 + vec2(71.3, 12.9));
		float vn_b = broad_patch(vw * 0.021 + vec2(5.7, 88.1));
		float vn_c = broad_patch(vw * 0.027 + vec2(40.2, 63.4));
		float vn = clamp(((vn_a * 0.62 + vn_b * 0.38) - 0.5) * 2.4, -1.0, 1.0);
		float vb = 1.0 + vn * 0.08 * mission_variation;
		vec3 vtint = mix(vec3(0.96, 0.985, 1.03), vec3(1.045, 1.0, 0.94), clamp((vn_c - 0.5) * 2.0 + 0.5, 0.0, 1.0));
		final_albedo *= vb * mix(vec3(1.0), vtint, clamp(mission_variation, 0.0, 1.0));
	}
	float land_wall = 0.0;
	if (landscape_mode && !marking_surface) {
		// Paket L1: Fels aus Neigung und Bild "Fels" (Steilhang mit Fels = Wand, begehbare Boeschung bleibt Boden).
		vec3 ln = normalize(ground_world_normal);
		float steep = 1.0 - clamp(ln.y, 0.0, 1.0);
		land_wall = smoothstep(0.20, 0.48, steep) * mix(0.30, 1.0, landscape_info.r);
		// Paket A2 Runde 3: Halde (Schuttfuss ohne Fels) ist Schutt, keine Wand - Wandtextur und -baender dort zurueck.
		land_wall *= 1.0 - 0.85 * min(a2_apron_strength, 1.0) * smoothstep(0.3, 0.8, land_apron) * (1.0 - smoothstep(0.2, 0.6, landscape_info.r));
		// Hochflaechen heller: einfacher Wert nach der geglaetteten Hoehe (fairer Vergleich zum Zielbild).
		if (l2_height_color > 0.0) {
			// Paket L2 Punkt 3: Farbe nach Hoehe (ersetzt den einfachen Helligkeitswert). Hochflaechen heller, blasser, cremig;
			// Senken tiefer rostfarben, mit Sandflecken. Quelle: landscape_info.a = geglaettete Hoehe / hoechste Stufe.
			float hk = min(l2_height_color, 1.0);
			float plateau = smoothstep(0.22, 0.80, landscape_info.a);
			float lowland = 1.0 - smoothstep(0.0, 0.40, landscape_info.a);
			float luma = dot(final_albedo, vec3(0.2126, 0.7152, 0.0722));
			if (a2_plateau_strength > 0.0) {
				// Paket A2 Stellschraube 4: Hochflaeche = dasselbe goldbraune Gestein wie die Wand, etwas heller; Farbe nach der
				// Hoehe (Bodenart-Flecken weitgehend ueberdeckt), grosse Platten mit Rissen, je Platte etwas andere Helligkeit.
				float a2s = min(a2_plateau_strength, 1.0);
				float a2_top = plateau * smoothstep(0.78, 0.95, ln.y) * hk;
				float a2_lum = mix(0.30, luma, 0.45);
				vec3 a2_rock = vec3(a2_lum) * pow(a2_plateau_tint, vec3(tint_gamma)) * a2_plateau_brightness;
				// Runde 7: kein Rissnetz mehr (wirkte wie getrocknete Erde). Die Schollen sind Geometrie (Plattenversatz im
				// Hoehenfeld, Kanten als Stufe mit Licht/Schatten); hier nur rau-fleckige Oberflaeche, Staubflecken, Steinchen.
				vec2 a2_tp = ground_world_position.xz;
				float a2_rough = (broad_patch(a2_tp * 1.7 + vec2(3.0, 1.0)) - 0.5) * 0.16 + (broad_patch(a2_tp * 5.5) - 0.5) * 0.10 * detail_visibility(a2_tp * 5.5);
				float a2_dust = smoothstep(0.50, 0.78, broad_patch(a2_tp * 0.21 + vec2(9.0, 2.0)));
				float a2_stain = smoothstep(0.58, 0.82, broad_patch(a2_tp * 0.37 + vec2(1.0, 13.0)));
				float a2_grit = smoothstep(0.82, 0.92, broad_patch(a2_tp * 9.0 + vec2(4.0, 4.0))) * detail_visibility(a2_tp * 9.0);
				a2_rock *= 1.0 + a2_rough;
				a2_rock = mix(a2_rock, a2_rock * pow(vec3(0.86, 0.74, 0.68), vec3(tint_gamma)), a2_stain * 0.45);
				a2_rock = mix(a2_rock, pow(vec3(0.95, 0.74, 0.56), vec3(tint_gamma)) * a2_plateau_brightness * 0.75, a2_dust * 0.40);
				a2_rock *= 1.0 - 0.30 * a2_grit;
				final_albedo = mix(final_albedo, a2_rock, a2_top * 0.88 * a2s);
				// Uebrige Hoehenaufhellung (Hang, Fuss der Platte) gedaempft wie bisher.
				final_albedo *= 1.0 + 0.06 * plateau * hk * (1.0 - a2_top);
			} else {
				vec3 cream = vec3(luma) * pow(vec3(1.26, 1.06, 0.84), vec3(tint_gamma)) * 1.12;
				final_albedo = mix(final_albedo, cream, plateau * 0.55 * hk);
				final_albedo *= 1.0 + 0.16 * plateau * hk;
			}
			final_albedo = mix(final_albedo, final_albedo * pow(vec3(0.88, 0.72, 0.66), vec3(tint_gamma)), lowland * 0.50 * hk);
			// Sandflecken in den Senken: grosse, weiche Flecken (nicht das Kleinmuster), in der Uebersicht ganz ausgeblendet.
			float low_sand = smoothstep(0.42, 0.80, broad_patch(ground_world_position.xz * 0.11 + vec2(4.0, 11.0)));
			final_albedo = mix(final_albedo, sediment_color.rgb * mix(0.86, 1.02, region), low_sand * lowland * 0.34 * hk * (1.0 - l2_calm));
		} else {
			final_albedo *= mix(0.93, 1.0 + landscape_height_light, smoothstep(0.05, 0.85, landscape_info.a));
		}
		if (a2_ground_unify > 0.0) {
			// Paket A2 Runde 5 (Stellschraube 5/6): Ebene ohne Fleckteppich. Farbton einheitlich orange-gold (Zielbild
			// b5522b/d86330), Helligkeit der Kacheln nur gedaempft uebernommen; dazu grosse Duenenwellen (3-8 Einheiten),
			// feine Rippel und Steinchen. Nicht auf Strasse, Pfad, Wand, Hochflaeche.
			vec2 a2_g = ground_world_position.xz;
			float a2_low = 1.0 - smoothstep(0.15, 0.45, landscape_info.a);
			float a2_k = min(a2_ground_unify, 1.0) * a2_low * (1.0 - tile_road) * (1.0 - smoothstep(0.05, 0.35, tile_sand)) * smoothstep(0.55, 0.85, ln.y);
			if (a2_k > 0.001) {
				float a2_gl = dot(final_albedo, vec3(0.2126, 0.7152, 0.0722));
				float a2_ratio = pow(clamp(a2_gl / a2_ground_luma, 0.4, 2.5), 0.35);
				// Zwei Farbtoene (rostorange / goldorange) in sehr grossen, weichen Feldern statt der Bodenart-Flecken.
				float a2_gold = smoothstep(0.30, 0.75, broad_patch(a2_g * 0.045 + vec2(3.0, 17.0)));
				vec3 a2_base = pow(mix(a2_ground_tint, a2_ground_tint_light, a2_gold), vec3(tint_gamma));
				// Duenen: Wellen quer zum Wind (Wind von links oben), Kamm-Lage verwellt; Luv heller, Lee dunkler.
				vec2 a2_wind = normalize(vec2(0.82, 0.57));
				float a2_ph = dot(a2_g, a2_wind) / 5.2 + (broad_patch(a2_g * 0.09 + vec2(5.0, 1.0)) - 0.5) * 2.4
					+ (broad_patch(vec2(dot(a2_g, vec2(-a2_wind.y, a2_wind.x)) * 0.12, 3.0)) - 0.5) * 1.6;
				float a2_f = fract(a2_ph);
				float a2_dune = smoothstep(0.0, 0.72, a2_f) - smoothstep(0.72, 1.0, a2_f);   // langsam hoch, steil hinunter
				float a2_dk = smoothstep(0.25, 0.65, broad_patch(a2_g * 0.06 + vec2(11.0, 4.0)));   // Duenenfelder
				float a2_rip = sin(dot(a2_g, a2_wind) * 14.0 + broad_patch(a2_g * 0.8) * 6.0) * detail_visibility(a2_g * 2.2);
				float a2_peb = smoothstep(0.84, 0.93, broad_patch(a2_g * 11.0 + vec2(2.0, 7.0))) * detail_visibility(a2_g * 11.0);
				float a2_v = a2_ratio * (1.0 + (a2_dune - 0.5) * 0.30 * a2_dk * (1.0 - 0.55 * l2_calm) + a2_rip * 0.035 * (1.0 - l2_calm)) * (1.0 - 0.28 * a2_peb);
				final_albedo = mix(final_albedo, a2_base * a2_v, a2_k);
			}
		}
		vec3 wall_albedo = landscape_wall_albedo(ground_world_position, ln, region, patch, tint_gamma);
		// Kachel 04 seitlich (wie K1): Gradienten im gleichfoermigen Ablauf, Abfragen hinter Gewichten.
		vec2 lw_zy = vec2(ground_world_position.z, ground_world_position.y) / cliff_tile_meters;
		vec2 lw_xy = vec2(ground_world_position.x, ground_world_position.y) / cliff_tile_meters;
		vec2 lw_zy_dx = dFdx(lw_zy);
		vec2 lw_zy_dy = dFdy(lw_zy);
		vec2 lw_xy_dx = dFdx(lw_xy);
		vec2 lw_xy_dy = dFdy(lw_xy);
		if (ground_tiles_enabled && cliff_texture_strength > 0.0 && land_wall > 0.001) {
			float wx = pow(abs(ln.x), 4.0);
			float wz = pow(abs(ln.z), 4.0);
			float wsum = max(wx + wz, 0.0001);
			wx /= wsum;
			wz /= wsum;
			vec3 lw_tex = vec3(0.0);
			if (wx > 0.02) {
				lw_tex += textureGrad(ground_tex_rock_canyon, lw_zy, lw_zy_dx, lw_zy_dy).rgb * wx;
			}
			if (wz > 0.02) {
				lw_tex += textureGrad(ground_tex_rock_canyon, lw_xy, lw_xy_dx, lw_xy_dy).rgb * wz;
			}
			lw_tex /= max((wx > 0.02 ? wx : 0.0) + (wz > 0.02 ? wz : 0.0), 0.0001);
			float lw_lum = dot(lw_tex, vec3(0.2126, 0.7152, 0.0722));
			float lw_mod = clamp(lw_lum / 0.186, 0.40, 1.80);
			wall_albedo *= mix(1.0, lw_mod, cliff_texture_strength * (1.0 - 0.9 * a2_wall_calm));
			wall_albedo = mix(wall_albedo, lw_tex * ground_tile_brightness, landscape_wall_texture_mix);
		}
		if (l2_wall_bands > 0.0 && land_wall > 0.001) {
			// Paket L2 Punkt 4: waagerechte Farbbaender nach Hoehe (rostrot, ocker, dunkelrot, hellgelb), nach der Wandtextur
			// daraufgelegt; Banddicke und Reihenfolge wechseln mit dem Band, die Lage wellt leicht.
			// Paket A2 Runde 3: ruhigere Wand = wenige breite Baender (a2_wall_calm 1: etwa 1,3 statt 3,4 je Einheit), blasser.
			float bt = ground_world_position.y * mix(3.4, 1.1, a2_wall_calm) + (broad_patch(ground_world_position.xz * 0.45 + vec2(3.0, 8.0)) - 0.5) * mix(0.9, 0.35, a2_wall_calm)
				+ (broad_patch(vec2(ground_world_position.x + ground_world_position.z * 0.63, ground_world_position.y * 0.9) * 1.3) - 0.5) * 0.35;
			float bi = floor(bt);
			vec3 band2 = mix(l2_band_color(bi), l2_band_color(bi + 1.0), smoothstep(0.84, 1.0, fract(bt)));
			// Runde 6: Sandstein-Baender kraeftig und unterscheidbar (gelb, rot, braun, hellbraun), 5-7 Baender ungleicher Dicke
			// (Hoehe nichtlinear verzerrt), waagerechte dunkle Fuge an jeder Bandgrenze, heller Kappenwulst unter der Oberkante.
			float a2_y = ground_world_position.y;
			float a2_bt = a2_y * 1.45 + 0.42 * sin(a2_y * 1.15 + 1.7) + (broad_patch(ground_world_position.xz * 0.35 + vec2(3.0, 8.0)) - 0.5) * 0.30;
			float a2_bi = floor(a2_bt);
			float a2_bf = fract(a2_bt);
			vec3 a2_band = mix(a2_band_color(a2_bi), a2_band_color(a2_bi + 1.0), smoothstep(0.90, 1.0, a2_bf));
			// Runde 7: die untersten zwei Baender (Hoehe bis ~1,5) hellbraun/ocker - niedrige Waende (bespielbare Hoehe)
			// fielen sonst ganz in ein dunkelrotes Band und wirkten fremd.
			a2_band = mix(vec3(1.10, 0.90, 0.70), a2_band, smoothstep(1.5, 2.5, a2_bt));
			a2_band = max(vec3(0.2), vec3(1.0) + (a2_band - vec3(1.0)) * 1.1);   // R8 1,1 (R7 1,3, R6 1,6: zu grell)
			a2_band *= 1.0 - 0.30 * (1.0 - smoothstep(0.0, 0.07, a2_bf)) * a2_wall_calm;
			float a2_cap = smoothstep(0.86, 0.95, landscape_info.a) * a2_wall_calm;
			a2_band = mix(a2_band, vec3(1.22, 1.08, 0.86), a2_cap * 0.85);
			band2 = mix(band2, a2_band, a2_wall_calm);
			wall_albedo *= pow(mix(vec3(1.0), band2, min(l2_wall_bands, 1.0)), vec3(tint_gamma));
		}
		final_albedo = mix(final_albedo, wall_albedo, land_wall);
		if (l2_road_tracks > 0.0 && land_rut > 0.0) {
			// Paket L2 Punkt 7: dunklere Spurrillen.
			final_albedo *= 1.0 - land_rut * 0.34 * min(l2_road_tracks, 1.5);
		}
		if (l2_edge_strength > 0.0) {
			// Paket L2 Punkt 4: heller Saum an der Oberkante (Kuppe, negative Kruemmung), dunkler Fuss (Mulde). Nur in der Naehe
			// von Fels (Bild "Fels"), damit das Kleinrelief keinen Saum erzeugt.
			float curv = landscape_curv * l2_curvature_scale;
			float near_wall = smoothstep(0.05, 0.35, landscape_info.r);
			// Auf der steilen Wand selbst gibt es keinen Saum (die Kruemmung springt dort von Punkt zu Punkt und zeichnete Zapfen):
			// Saum nur auf dem fast ebenen Teil an der Kante, Fuss auch auf dem sanfteren Hang davor.
			float crest = smoothstep(0.12, 0.70, -curv) * near_wall * smoothstep(0.80, 0.98, ln.y) * min(l2_edge_strength, 1.5);
			float foot = smoothstep(0.12, 0.70, curv) * near_wall * smoothstep(0.45, 0.85, ln.y) * min(l2_edge_strength, 1.5);
			// Paket A2 Runde 8: kein dunkler Fussstreifen auf Halde und Auslauf (Schuttfuss ist hell).
			foot *= 1.0 - smoothstep(0.2, 0.6, land_apron) * min(a2_apron_strength, 1.0);
			// Saum = blasse Bruchkante (cremig, nicht gesaettigt orange), Fuss = dunkler Schatten am Wandfuss.
			vec3 crest_color = pow(vec3(0.97, 0.80, 0.60), vec3(tint_gamma)) * 0.95;
			final_albedo = mix(final_albedo, crest_color, min(crest, 1.0) * 0.62);
			final_albedo = mix(final_albedo, final_albedo * pow(vec3(0.66, 0.58, 0.56), vec3(tint_gamma)), min(foot, 1.0) * 0.70);
		}
		if (a2_apron_strength > 0.0 && land_apron > 0.001) {
			// Paket A2 Stellschraube 3: Schuttfuss am Massiv, etwa 1 bis 1,5 Felder breit: dunkler und roeter als der Boden,
			// Rand in Lappen (Schuttfaecher), Rinnen hangab auf dem Hangfuss, kleine Steinchen.
			vec2 a2_xz = ground_world_position.xz;
			float a2_lobe = (broad_patch(a2_xz * 0.85 + vec2(7.0, 3.0)) - 0.5) * 0.55 + (broad_patch(a2_xz * 2.3 + vec2(1.0, 9.0)) - 0.5) * 0.25;
			float a2_ap = smoothstep(0.05, 0.85, land_apron + a2_lobe * 0.6) * (1.0 - land_wall) * min(a2_apron_strength, 1.0);
			vec2 a2_n = ln.xz;
			float a2_slope = smoothstep(0.04, 0.30, length(a2_n));
			vec2 a2_t = length(a2_n) > 0.0001 ? vec2(-a2_n.y, a2_n.x) / length(a2_n) : vec2(1.0, 0.0);
			float a2_rill = smoothstep(0.45, 0.80, broad_patch(vec2(dot(a2_xz, a2_t) * 4.5, ground_world_position.y * 0.8 + 3.0)));
			float a2_peb = smoothstep(0.80, 0.90, broad_patch(a2_xz * 13.0 + vec2(5.0, 2.0))) * detail_visibility(a2_xz * 13.0);
			// Runde 6: Halde/Schuttfuss bekommt EINE eigene Schuttfarbe (helles Sand-Orange, etwas roeter/dunkler als die Ebene)
			// statt die darunterliegende Kachel nur einzufaerben - die Massivfelder tragen Bodenart "rock": deren Felskachel
			// gab auf dem Hang das graue Fleckstueck, ihr Rot mit der alten Fusstoenung die dunkelroten Fransen.
			vec3 a2_scree = pow(mix(a2_ground_tint, a2_ground_tint_light, 0.45) * a2_apron_tint, vec3(tint_gamma)) * 1.15;   // R8: heller (R6/R7 0,95)
			float a2_sl = dot(final_albedo, vec3(0.2126, 0.7152, 0.0722));
			a2_scree *= pow(clamp(a2_sl / a2_ground_luma, 0.5, 2.0), 0.25);
			final_albedo = mix(final_albedo, a2_scree, a2_ap);
			final_albedo *= 1.0 - a2_ap * (0.16 * a2_rill * a2_slope + 0.22 * a2_peb);
		}
		if (l2_normal_strength > 0.0) {
			// Paket L2 Punkt 1: Tiefenbild der Kacheln kippt die Normale (nur flacher Boden, nicht die Wand, nicht in der Uebersicht).
			float nm_flat = smoothstep(0.60, 0.92, ln.y) * (1.0 - land_wall) * (1.0 - l2_calm);
			vec3 nm_tilt = vec3(land_nm.x, 0.0, land_nm.y) * (l2_normal_strength * nm_flat);
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nm_tilt, 0.0)).xyz);
		}
	}
	if ((rock_strata || landscape_mode) && cliff_foot_sand_strength > 0.0 && cliff_foot_info.y > 0.5) {
		// Paket K2: heller Sandsaum am Wandfuss in sediment_color. Obergrenze der Hoehe wechselt mit zwei
		// Rauschen laengs der Wand (Rand gebrochen), unten wird der Saum dichter. Nur Wandflaechen.
		// Paket L1: in der Landschaft Wand und Schuttfuss (aus dem Netz) statt der Wandflaechen.
		float k2_wall = landscape_mode ? max(land_wall, landscape_info.g) : 1.0 - smoothstep(0.40, 0.88, ground_world_normal.y);
		float k2_along = abs(ground_world_normal.x) > abs(ground_world_normal.z) ? ground_world_position.z : ground_world_position.x;
		float k2_coarse = broad_patch(vec2(k2_along * 9.0, 4.0 + cliff_foot_info.x * 3.0));
		float k2_fine = broad_patch(vec2(k2_along * 31.0 + 7.0, ground_world_position.y * 40.0));
		// Bis 0,8 m: unten deckend, nach oben weich auslaufend; die Obergrenze wechselt grob (Wehen) und fein (Koernung).
		float k2_top = cliff_foot_sand_height * clamp(0.38 + 0.62 * k2_coarse + 0.22 * (k2_fine - 0.5), 0.22, 1.0);
		float k2_above = ground_world_position.y - cliff_foot_info.x + (k2_fine - 0.5) * cliff_foot_sand_height * 0.30;
		float k2_sand = (1.0 - smoothstep(k2_top * 0.20, k2_top, k2_above)) * k2_wall;
		// Paket A2: am Massiv ersetzt der Schuttfuss den hellen Sandsaum weitgehend.
		k2_sand *= 1.0 - 0.75 * min(a2_apron_strength, 1.0) * smoothstep(0.2, 0.6, land_apron);
		vec3 k2_color = sediment_color.rgb * mix(0.90, 1.08, k2_fine);
		final_albedo = mix(final_albedo, k2_color, clamp(k2_sand * cliff_foot_sand_strength * 0.95, 0.0, 1.0));
	}
	if (landscape_mode) {
		// Paket L2 Punkt 5: Wolkenschatten (globaler Wert), kuehler Ton; Staerke 0 = Faktor genau 1.
		final_albedo *= l2_cloud_tint(ground_world_position.xz, tint_gamma);
	}
	if (landscape_mode && !marking_surface && (l3_grid_strength > 0.0 || l3_edge_strength > 0.0 || l3_pad_dust > 0.0)) {
		// Paket L3: Gitter und gesperrte Kanten beim Befehlen.
		vec2 l3_pp = ground_world_position.xz / l3_cell_size;
		float l3_px = max(length(fwidth(l3_pp)), 0.0001);
		float l3_mask = 0.0;
		for (int fi = 0; fi < 4; fi++) {
			vec4 fo = l3_focus[fi];
			if (fo.w > 0.5) {
				l3_mask = max(l3_mask, 1.0 - smoothstep(fo.z * 0.55, fo.z, distance(l3_pp, fo.xy)));
			}
		}
		float l3_grid_m = max(l3_mask, l3_global_grid) * l3_grid_strength;
		float l3_edge_m = max(l3_mask, l3_global_edges) * l3_edge_strength;
		if (l3_grid_m > 0.002 || l3_edge_m > 0.002 || l3_pad_dust > 0.0) {
			vec2 l3_centre;
			ivec2 l3_cell = l3_cell_of(l3_pp, l3_centre);
			vec2 l3_loc = l3_pp - l3_centre;
			float l3_flat = smoothstep(0.50, 0.85, normalize(ground_world_normal).y);
			if (l3_grid_m > 0.002) {
				float l3_edge_d = 0.5 - max(abs(l3_loc.x), max(abs(dot(l3_loc, vec2(0.5, 0.8660254))), abs(dot(l3_loc, vec2(-0.5, 0.8660254)))));
				float l3_aa = l3_px;
				float l3_hw = max(0.0035, l3_aa * 0.55);
				float l3_line = 1.0 - smoothstep(l3_hw, l3_hw + l3_aa, l3_edge_d);
				vec3 l3_col = pow(vec3(1.0, 0.92, 0.78), vec3(tint_gamma));
				final_albedo = mix(final_albedo, l3_col, l3_line * l3_grid_m * l3_flat * 0.17);
			}
			if (l3_edge_m > 0.002) {
				// Gesperrte Kanten: Das Kantenbild (Kantenlogik des Hoehenfelds) sagt, WO ein Wandfuss liegt (dieses Feld oder ein
				// Nachbarfeld hat eine gesperrte Fusskante); die Linie selbst folgt der echten Oberflaeche: dort, wo der Boden
				// 0,035 bis 0,1 Einheiten ueber die Fusshoehe der Wand ansteigt (cliff_foot_info.x aus dem Netz). So folgt sie der
				// verschobenen, gerundeten Kante und nicht dem Sechseck.
				float l3_near_edge = 0.0;
				if (cliff_foot_info.y > 0.5) {
					ivec2 l3_tc = l3_cell - l3_edge_origin;
					for (int ni = 0; ni < 7; ni++) {
						ivec2 l3_nc = ni == 0 ? l3_tc : l3_tc + L3_NB[ni - 1];
						if (l3_nc.x >= 0 && l3_nc.y >= 0 && l3_nc.x < l3_edge_size.x && l3_nc.y < l3_edge_size.y) {
							if (texelFetch(l3_foot_edges, l3_nc, 0).r > 0.001) {
								l3_near_edge = 1.0;
							}
						}
					}
				}
				if (l3_near_edge > 0.5) {
					float l3_above = ground_world_position.y - cliff_foot_info.x;
					float l3_band = smoothstep(0.030, 0.055, l3_above) * (1.0 - smoothstep(0.070, 0.100, l3_above));
					final_albedo = mix(final_albedo, final_albedo * pow(vec3(0.40, 0.34, 0.32), vec3(tint_gamma)), l3_band * l3_edge_m * 0.80);
				}
			}
			if (l3_pad_dust > 0.0 && l2_calm < 0.98) {
				// Paket L3 Punkt 4: Staubrand am Fuss von Gebaeuden und Pads (Kanal G des Kantenbildes = Pad-/Gebaeudefeld, keine
				// Strassen): helle Sedimentfarbe in den Nachbarfeldern, Breite und Dichte wechseln mit Rauschen.
				// Die Abfrage-Stelle wird mit grobem Rauschen verschoben (bis 0,2 Felder), damit der Rand nicht dem Sechseck folgt.
				vec2 l3_dp = l3_pp + (vec2(broad_patch(l3_pp * 1.9 + vec2(2.0, 7.0)), broad_patch(l3_pp * 1.9 + vec2(31.0, 3.0))) - 0.5) * 0.45;
				vec2 l3_dcentre;
				ivec2 l3_dc = l3_cell_of(l3_dp, l3_dcentre);
				vec2 l3_dloc = l3_dp - l3_dcentre;
				ivec2 l3_dt = l3_dc - l3_edge_origin;
				float l3_pad_here = 0.0;
				if (l3_dt.x >= 0 && l3_dt.y >= 0 && l3_dt.x < l3_edge_size.x && l3_dt.y < l3_edge_size.y) {
					l3_pad_here = texelFetch(l3_foot_edges, l3_dt, 0).g;
				}
				if (l3_pad_here < 0.5) {
					float l3_ring = 0.0;
					float l3_wn = broad_patch(ground_world_position.xz * 2.6 + vec2(9.0, 4.0));
					for (int dj = 0; dj < 6; dj++) {
						ivec2 l3_nt = l3_dt + L3_NB[dj];
						if (l3_nt.x >= 0 && l3_nt.y >= 0 && l3_nt.x < l3_edge_size.x && l3_nt.y < l3_edge_size.y && texelFetch(l3_foot_edges, l3_nt, 0).g > 0.5) {
							float l3_pd = 0.5 - dot(l3_dloc, L3_DIR[dj]);
							l3_ring = max(l3_ring, 1.0 - smoothstep(0.0, 0.16 + 0.24 * l3_wn, l3_pd));
						}
					}
					float l3_grain = 0.45 + 0.55 * broad_patch(ground_world_position.xz * 9.0);
					float l3_dust = l3_ring * l3_ring * l3_grain * smoothstep(0.75, 0.95, normalize(ground_world_normal).y) * l3_pad_dust * (1.0 - l2_calm);
					final_albedo = mix(final_albedo, sediment_color.rgb * 1.04, clamp(l3_dust, 0.0, 1.0) * 0.42);
				}
			}
		}
	}
	float l4_k = 0.0;
	float l4n_k = 0.0;
	if (l4_out > 0.0) {
		// Paket L4n: erst dem Nebelton zu, dann der Dunst darueber (aussen bleibt der Ring im Hintergrundton).
		l4n_k = l4n_fog_strength * mix(1.0, l4n_fog_far, smoothstep(0.0, l4n_fog_fade, l4_out));
		final_albedo = mix(final_albedo, l4n_fog_color, l4n_k);
		l4_k = smoothstep(l4_haze_range.x, l4_haze_range.y, l4_out) * l4_haze_strength;
		final_albedo = mix(final_albedo, l4_haze_color, l4_k);
	}
	if (landscape_mode && a2_shade_side > 0.0 && land_wall > 0.001) {
		// Paket A2 Runde 4: Schattenseite der Wand dunkler und erdiger (Zielbild 7b3823): sonst leuchtet die rote Wand im
		// rostfarbenen Himmelslicht fast wie beschienen.
		float a2_av = 1.0 - smoothstep(-0.25, 0.15, dot(normalize(ground_world_normal), normalize(sun_direction_world)));
		float a2_sh = a2_av * land_wall * min(a2_shade_side, 1.0);
		float a2_l = dot(final_albedo, vec3(0.2126, 0.7152, 0.0722));
		final_albedo = mix(final_albedo, mix(vec3(a2_l), final_albedo, 0.65) * 0.50, a2_sh);   // R7: 0,62 -> 0,50
	}
	if (reference_painted_palette && !marking_surface && !paved_surface && !authored_paving_wear) {
		// Inherit the archived Aschental pigments while keeping this map's
		// authored surface blend, material grain and measured cliff geometry.
		float ref_paint = broad_patch(ground_world_position.xz * 0.14);
		float ref_wall = rock_strata ? 1.0 - smoothstep(0.45, 0.90, ground_world_normal.y) : land_wall;
		float ref_crown = smoothstep(0.62, 0.92, ground_world_normal.y) * max(tile_rock, rock_strata ? 1.0 : 0.0);
		vec3 ref_pigment = mix(reference_clay.rgb, reference_sand.rgb, 0.32 + 0.48 * ref_paint);
		ref_pigment = mix(ref_pigment, mix(reference_sand.rgb, reference_crest.rgb, 0.28), ref_crown);
		ref_pigment = mix(ref_pigment, reference_rust.rgb * 0.74, ref_wall);
		float ref_value = dot(final_albedo, vec3(0.2126, 0.7152, 0.0722));
		ref_pigment *= clamp(pow(ref_value / 0.185, 0.36), 0.64, 1.30);
		float ref_strength = 0.62 * (1.0 - max(tile_water, tile_road));
		final_albedo = mix(final_albedo, ref_pigment, ref_strength);
	}
	ALBEDO = final_albedo;
	if (rock_strata) {
		// Warm ground bounce keeps shaded cliff faces readable instead of
		// dropping to black; strongest near the foot, none on the crown.
		float shade_wall = 1.0 - smoothstep(0.40, 0.88, ground_world_normal.y);
		float averted = 1.0 - smoothstep(-0.30, 0.20, dot(normalize(ground_world_normal), normalize(sun_direction_world)));
		EMISSION = ALBEDO * vec3(1.0, 0.84, 0.74) * (0.12 + 0.62 * averted) * shade_wall * rock_facet_strength;
	} else if (landscape_mode) {
		// Paket L1: derselbe warme Rueckschein auf den Landschaftswaenden.
		float averted = 1.0 - smoothstep(-0.30, 0.20, dot(normalize(ground_world_normal), normalize(sun_direction_world)));
		EMISSION = ALBEDO * vec3(1.0, 0.84, 0.74) * (0.12 + 0.62 * averted) * land_wall * rock_facet_strength * landscape_wall_bounce;
	}
	if (l4_k > 0.0) {
		EMISSION *= 1.0 - l4_k;
	}
	if (l4n_k > 0.0) {
		EMISSION *= 1.0 - l4n_k;
	}
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}

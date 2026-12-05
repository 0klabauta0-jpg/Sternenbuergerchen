shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Grafik S1 (28.11.): Staub fuer die Tripo-Modelle (Gebaeude, Requisiten).
// Uebernimmt das Originalmaterial (Albedo, Normal, ORM bzw. Rauheit/Metall, Emission) und legt Staub darauf:
//  - Fuss: vom Boden bis foot_height_m, unten stark, nach oben weich, Rand durch ruhiges Welt-Rauschen gebrochen.
//  - Oberseiten: Weltnormale nach oben -> duenner fleckiger Schleier.
// Alles in Weltkoordinaten (Drehen/Skalieren des Modells aendert nichts). Staub mischt NUR Albedo, Rauheit,
// Metall (und daempft Normal/AO); die Emission bleibt unveraendert.

#include "res://shaders/terrain/l2_cloud_shadow.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float brightness = 1.0;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);

uniform bool use_normal = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 1.0;

// ORM bzw. Rauheit/Metall/AO: eine gemeinsame Textur, je Wert eine Kanal-Maske (Rot, Gruen, Blau, Alpha oder Grau).
uniform bool use_orm = false;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 roughness_mask = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 metallic_mask = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec4 ao_mask = vec4(1.0, 0.0, 0.0, 0.0);
uniform bool use_ao = false;
uniform bool use_rough_tex = false;
uniform bool use_metal_tex = false;
uniform float roughness_value = 1.0;
uniform float metallic_value = 0.0;
uniform float specular_value = 0.5;

uniform bool use_emission = false;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 1.0;
uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// Staub
uniform vec4 dust_color : source_color = vec4(0.70, 0.45, 0.31, 1.0);
uniform float units_per_meter = 1.0;      // Welteinheiten je Meter; setzt immer frontier_model_dust.gd aus field_asset_scale.gd
uniform float foot_height_m = 0.6;
uniform float foot_strength = 1.0;
uniform float top_strength = 1.0;
uniform float dust_strength = 1.0;        // je Eintrag
uniform float ground_base_model = 0.0;    // Bodenhoehe in Modell-Einheiten des Netzes (y im Netzraum)

// Paket L4: ferne Felsen im Ring stehen im Staubdunst (je Instanz gesetzt; 0 = aus, Bild wie vorher).
uniform vec4 l4_haze_color : source_color = vec4(0.705, 0.45, 0.362, 1.0);
instance uniform float l4_haze : hint_range(0.0, 1.0) = 0.0;
// Paket L4n: Nebel des Krieges auf Landmarken und fernen Felsen (je Instanz; 0 = aus, Bild wie vorher). Farbe = Nebelton der Karte.
uniform vec4 l4n_fog_color : source_color = vec4(0.02, 0.05, 0.06, 1.0);
instance uniform float l4n_fog : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;
varying vec3 v_wnormal;
varying float v_ground;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
		mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
		mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world = w.xyz;
	v_wnormal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Boden = Punkt (0, ground_base_model, 0) im Netzraum: gilt auch fuer MultiMesh (MODEL_MATRIX enthaelt dort die Instanzmatrix).
	v_ground = (MODEL_MATRIX * vec4(0.0, ground_base_model, 0.0, 1.0)).y;
	UV = UV * uv1_scale.xy + uv1_offset.xy;
}

void fragment() {
	vec4 albedo_sample = texture(albedo_tex, UV) * albedo_color;
	vec3 albedo = albedo_sample.rgb * brightness;

	float rough = roughness_value;
	float metal = metallic_value;
	float ao = 1.0;
	if (use_orm) {
		vec4 orm = texture(orm_tex, UV);
		if (use_rough_tex) {
			rough = roughness_value * dot(orm, roughness_mask);
		}
		if (use_metal_tex) {
			metal = metallic_value * dot(orm, metallic_mask);
		}
		if (use_ao) {
			ao = dot(orm, ao_mask);
		}
	}

	// ---- Staub in Metern, Weltkoordinaten ----
	float upm = max(units_per_meter, 0.0001);
	vec3 pm = v_world / upm;
	float n_broad = vnoise(pm * 0.55 + vec3(3.1, 7.7, 1.3));
	float n_mid = vnoise(pm * 1.9 + vec3(11.3, 2.9, 5.1));
	float n_fine = vnoise(pm * 6.5 + vec3(5.7, 13.1, 8.3));
	float height_m = (v_world.y - v_ground) / upm;
	float foot_h = max(foot_height_m, 0.05);
	// Rand gebrochen: das Rauschen verschiebt die Hoehe, an der der Staub ausklingt.
	float broken = height_m + ((n_broad - 0.5) * 0.9 + (n_mid - 0.5) * 0.5) * foot_h * 0.8;
	float foot = (1.0 - smoothstep(0.0, foot_h, broken)) * mix(0.72, 1.0, n_mid);
	foot = foot * clamp(foot_strength, 0.0, 2.0) * 0.88;
	// Oberseiten: duenner fleckiger Schleier.
	float up = smoothstep(0.6, 0.9, v_wnormal.y);
	float patches = smoothstep(0.30, 0.68, n_broad * 0.62 + n_mid * 0.38);
	float top = up * (0.15 + 0.85 * patches) * mix(0.8, 1.0, n_fine) * clamp(top_strength, 0.0, 2.0) * 0.55;
	float dust = clamp((foot + top) * max(dust_strength, 0.0), 0.0, 0.92);

	// Paket L2: Wolkenschatten (globaler Wert, Staerke 0 = Faktor genau 1).
	ALBEDO = mix(albedo, dust_color.rgb, dust) * l2_cloud_tint(v_world.xz, OUTPUT_IS_SRGB ? 1.0 : 2.2);
	ALBEDO = mix(ALBEDO, l4n_fog_color.rgb, l4n_fog);
	ALBEDO = mix(ALBEDO, l4_haze_color.rgb, l4_haze);
	ROUGHNESS = clamp(mix(rough, 0.95, dust), 0.0, 1.0);
	METALLIC = clamp(mix(metal, 0.0, dust), 0.0, 1.0);
	SPECULAR = specular_value * (1.0 - l4n_fog);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale * (1.0 - 0.5 * dust);
	}
	if (use_ao) {
		AO = ao;
		AO_LIGHT_AFFECT = 0.0;
	}
	if (use_emission) {
		vec3 e = emission_color.rgb * emission_energy;
		if (use_emission_tex) {
			e *= texture(emission_tex, UV).rgb;
		}
		EMISSION = e;
	}
	if (l4_haze > 0.0) {
		EMISSION *= 1.0 - l4_haze;
	}
	if (l4n_fog > 0.0) {
		EMISSION *= 1.0 - l4n_fog;
	}
}

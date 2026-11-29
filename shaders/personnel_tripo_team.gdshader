shader_type spatial;
// Freund/Feind-Faerbung der Tripo-Kampffiguren (Paket Figuren-Umstellung, 28.11.2026). Nur Darstellung.
// Ersetzt das glTF-Material der Figur (Basisfarbe, Normalen, Metall/Rauheit) und faerbt den orangen
// Schulter-/Brust-Streifen in die Teamfarbe um. Erkennung des Streifens ueber ein Farbton-Fenster im
// sRGB-Raum (wie im Bild), wahlweise ueber eine gemalte Maske (team_mask_texture, Rotkanal).
// Dazu: leichte Koerpertoenung (nur Feind) und ein Randlicht in Teamfarbe fuer die Lesbarkeit von weit oben.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform sampler2D metal_rough_texture : hint_default_white, filter_linear_mipmap; // glTF: G = Rauheit, B = Metall
uniform sampler2D team_mask_texture : hint_default_black, filter_linear_mipmap;
uniform bool use_normal_texture = false;
uniform bool use_metal_rough_texture = false;
uniform bool use_mask_texture = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float metallic_scale = 1.0;
uniform float roughness_scale = 1.0;
uniform vec4 team_color : source_color = vec4(0.50, 0.88, 0.86, 1.0);
uniform vec4 body_tint : source_color = vec4(1.0);
uniform float body_tint_strength = 0.0;
uniform float stripe_hue_min = 0.03;
uniform float stripe_hue_max = 0.12;
uniform float stripe_sat_min = 0.45;
uniform float stripe_val_min = 0.20;
uniform float rim_strength = 0.30;
uniform float stripe_glow = 0.25;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 linear_to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

void fragment() {
	vec3 a = texture(albedo_texture, UV).rgb * albedo_color.rgb;
	vec3 hsv = rgb2hsv(linear_to_srgb(a));
	float stripe = use_mask_texture ? texture(team_mask_texture, UV).r
		: smoothstep(stripe_sat_min, stripe_sat_min + 0.10, hsv.y) * smoothstep(stripe_val_min, stripe_val_min + 0.08, hsv.z)
		  * step(stripe_hue_min, hsv.x) * step(hsv.x, stripe_hue_max);
	vec3 base = mix(a, a * body_tint.rgb, body_tint_strength);
	vec3 recolored = team_color.rgb * mix(0.55, 1.0, clamp(hsv.z * 1.6, 0.0, 1.0));
	ALBEDO = mix(base, recolored, stripe);
	vec4 mr = use_metal_rough_texture ? texture(metal_rough_texture, UV) : vec4(1.0);
	ROUGHNESS = clamp(mr.g * roughness_scale, 0.0, 1.0);
	METALLIC = clamp(mr.b * metallic_scale, 0.0, 1.0);
	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, UV).rgb;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = team_color.rgb * (rim * rim_strength + stripe * stripe_glow);
}

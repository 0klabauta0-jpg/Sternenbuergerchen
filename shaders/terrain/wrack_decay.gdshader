shader_type spatial;
render_mode diffuse_burley;

// Weltraum P4 Wrackstation: Verfallsüberzug für wiederverwendete Polisa-Tripo-Bauteile.
// Muster: shaders/terrain/frontier_building_wear.gdshader (stabiles Rauschen, Weltkoordinaten,
// kein Displacement, keine Animation). Vier Schichten: Entsättigung, Rost mit Kantenmaske,
// Ruß von unten, Risse. Ein Material je importierter Quellfläche, geteilt von allen Instanzen.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform bool use_albedo_texture = false;
uniform vec4 base_color : source_color = vec4(0.72, 0.74, 0.76, 1.0);
uniform vec4 rust_color : source_color = vec4(0.48, 0.21, 0.10, 1.0);
uniform vec4 rust_deep_color : source_color = vec4(0.24, 0.11, 0.06, 1.0);
uniform vec4 soot_color : source_color = vec4(0.06, 0.055, 0.05, 1.0);
uniform float desaturation : hint_range(0.0, 1.0) = 0.55;
uniform float rust_amount : hint_range(0.0, 1.0) = 0.55;
uniform float soot_amount : hint_range(0.0, 1.0) = 0.6;
uniform float crack_amount : hint_range(0.0, 1.0) = 0.5;
// Deckebene der Station (Layout-y); Ruß steigt von hier und von Unterseiten auf.
uniform float deck_height = 0.0;
uniform float soot_rise = 2.4;
uniform float pattern_seed = 7.3;
varying vec3 world_position;
varying vec3 world_normal;

float stable_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + ivec2(4096));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 16777215u) / 16777215.0;
}

float soft_field(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(stable_hash(cell), stable_hash(cell + vec2(1.0, 0.0)), u.x),
		mix(stable_hash(cell + vec2(0.0, 1.0)), stable_hash(cell + vec2(1.0)), u.x), u.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 p = world_position;
	vec4 source = use_albedo_texture ? texture(albedo_texture, UV) : vec4(1.0);
	vec3 paint = source.rgb * base_color.rgb;
	// Triplanar-ähnliche Projektion: Wände nach Blickachse, Böden in xz.
	float up = abs(n.y);
	vec2 wall_uv = mix(p.xy, p.zy, smoothstep(0.45, 0.9, abs(n.x)));
	vec2 uv = mix(wall_uv, p.xz, smoothstep(0.55, 0.9, up));
	vec2 seed = vec2(pattern_seed, pattern_seed * 0.61);
	float broad = soft_field(uv * 0.32 + seed);
	float middle = soft_field(uv * 1.35 + seed.yx + broad * 0.8);
	float fine = soft_field(uv * 6.5 + seed * 1.7);
	// 1. Entsättigt und etwas abgedunkelt: die Station ist lange aufgegeben.
	float luminance = dot(paint, vec3(0.299, 0.587, 0.114));
	paint = mix(paint, vec3(luminance) * vec3(0.97, 0.95, 0.92), desaturation);
	paint *= mix(0.78, 0.92, broad);
	// 2. Rost: an Kanten (Normalensprung im Bildraum) und in breiten Flecken, nie flächendeckend.
	float edge = clamp(length(fwidth(n)) * 2.2, 0.0, 1.0);
	float patch_mask = smoothstep(0.52, 0.80, broad * 0.65 + middle * 0.35);
	float rust = clamp(edge * smoothstep(0.30, 0.65, middle) + patch_mask * smoothstep(0.35, 0.75, fine * 0.5 + middle * 0.5), 0.0, 1.0) * rust_amount;
	vec3 rust_tone = mix(rust_deep_color.rgb, rust_color.rgb, smoothstep(0.25, 0.75, fine));
	paint = mix(paint, rust_tone, rust * 0.85);
	// Rostläufer unter den Flecken auf Wänden.
	float runs = (1.0 - up) * smoothstep(0.62, 0.88, soft_field(vec2(uv.x * 4.0, uv.y * 0.35) + seed)) * patch_mask;
	paint = mix(paint, rust_deep_color.rgb, runs * 0.35 * rust_amount);
	// 3. Ruß von unten (Brand im Unterdeck) und an allen Unterseiten.
	float height = p.y - deck_height + (broad - 0.5) * 0.9;
	float soot = (1.0 - smoothstep(-0.6, soot_rise, height)) * mix(0.55, 1.0, middle);
	soot = max(soot, smoothstep(0.2, -0.7, n.y) * 0.8);
	soot *= smoothstep(0.25, 0.55, soft_field(uv * 0.55 + seed * 2.3) + 0.25);
	paint = mix(paint, soot_color.rgb, clamp(soot * soot_amount, 0.0, 0.85));
	// 4. Risse: dünne Linien entlang einer Isolinie des Rauschens, nur in einzelnen Zonen.
	float crack_zone = smoothstep(0.58, 0.78, soft_field(uv * 0.21 + seed.yx * 3.1));
	float iso = abs(soft_field(uv * 2.6 + seed * 0.4) - 0.5);
	float line_width = fwidth(soft_field(uv * 2.6 + seed * 0.4)) * 1.2 + 0.006;
	float crack = (1.0 - smoothstep(0.0, line_width, iso)) * crack_zone * crack_amount;
	paint = mix(paint, soot_color.rgb * 0.6, crack * 0.9);
	ALBEDO = clamp(paint, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(0.82 + rust * 0.15 + soot * 0.05, 0.0, 1.0);
	METALLIC = mix(0.25, 0.05, clamp(rust + soot, 0.0, 1.0));
	SPECULAR = 0.4;
}

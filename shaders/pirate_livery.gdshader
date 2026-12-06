shader_type spatial;
// Weltraum P2: Piratenlackierung als Material-Override auf dem vorhandenen Schiffsmodell (kein zweites Modell).
// Dunkles Graphit aus der Helligkeit der Originaltextur, Rostrot-Flecken, grob uebermalte Kennung mittschiffs,
// gelb-schwarze Warnstreifen am Bug. Die Nase liegt im Modellraum auf +Z (wie bei der Orbit-Sprite-Aufnahme);
// ship_livery_catalog rechnet diese Achse je Mesh in dessen lokale Koordinaten um (nose_axis/side_axis).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = false;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D normal_tex : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_normal_tex = false;
uniform vec4 graphite_dark : source_color = vec4(0.07, 0.075, 0.08, 1.0);
uniform vec4 graphite_light : source_color = vec4(0.30, 0.30, 0.31, 1.0);
uniform vec4 rust_color : source_color = vec4(0.50, 0.15, 0.07, 1.0);
uniform vec4 paint_color : source_color = vec4(0.36, 0.08, 0.05, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.86, 0.62, 0.08, 1.0);
uniform float rust_amount : hint_range(0.0, 1.0) = 0.38;
uniform vec3 nose_axis = vec3(0.0, 0.0, 1.0);
uniform vec3 side_axis = vec3(1.0, 0.0, 0.0);
uniform float model_min_z = -8.0;
uniform float model_length_z = 16.0;
uniform float bow_fraction : hint_range(0.0, 0.5) = 0.16;
uniform float stripe_frequency = 1.1;
uniform float id_center = 0.48;
uniform float id_half_length = 0.09;

varying vec3 model_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	model_pos = VERTEX;
}

void fragment() {
	vec3 original = base_color.rgb;
	if (has_albedo_tex) original *= texture(albedo_tex, UV).rgb;
	float lum = dot(original, vec3(0.299, 0.587, 0.114));
	vec3 color = mix(graphite_dark.rgb, graphite_light.rgb, smoothstep(0.05, 0.85, lum));
	// Rostflecken: zwei Rauschlagen, an Kanten (hohe Helligkeitsunterschiede der Vorlage) etwas staerker.
	float n = value_noise(model_pos * 0.55) * 0.65 + value_noise(model_pos * 2.1) * 0.35;
	float rust = smoothstep(1.0 - rust_amount, 1.0 - rust_amount + 0.18, n);
	color = mix(color, rust_color.rgb * (0.7 + 0.5 * lum), rust);
	float along_raw = dot(model_pos, nose_axis);
	float side = dot(model_pos, side_axis);
	float along = clamp((along_raw - model_min_z) / max(model_length_z, 0.001), 0.0, 1.0);
	// Grob uebermalte Kennung: ein ausgefranster Farbbalken mittschiffs ueber der alten Beschriftung.
	float ragged = (value_noise(model_pos * vec3(3.0, 6.0, 1.5)) - 0.5) * 0.05;
	float id_band = 1.0 - smoothstep(id_half_length - 0.01, id_half_length + 0.01, abs(along - id_center) + ragged);
	color = mix(color, paint_color.rgb * (0.8 + 0.3 * value_noise(model_pos * 9.0)), id_band * step(0.25, abs(side)));
	// Warnstreifen am Bug: schraege gelb-schwarze Baender im vorderen Teil.
	float bow = smoothstep(1.0 - bow_fraction, 1.0 - bow_fraction + 0.015, along);
	float stripes = step(0.5, fract((along_raw + side * 0.8) * stripe_frequency));
	vec3 stripe_rgb = mix(vec3(0.05), stripe_color.rgb * (0.75 + 0.35 * lum), stripes);
	float worn = smoothstep(0.25, 0.6, value_noise(model_pos * 4.0));
	color = mix(color, stripe_rgb, bow * mix(0.55, 1.0, worn));
	ALBEDO = color;
	ROUGHNESS = mix(0.62, 0.9, rust);
	METALLIC = mix(0.45, 0.1, rust);
	if (has_normal_tex) NORMAL_MAP = texture(normal_tex, UV).rgb;
}

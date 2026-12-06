shader_type spatial;
// Weltraum P4: Asteroiden-Kulisse der Wrackstation aus den Bodenfelsen (felsen_20261129).
// Die Felsen sind für den Boden gebaut: unten offen und wüstenrot. Im All drehen sie frei,
// deshalb beidseitig zeichnen und die Textur zu kühlem Mondgrau entsättigen.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_texture = true;
uniform vec4 rock_color : source_color = vec4(0.27, 0.27, 0.29, 1.0);
uniform float detail_contrast : hint_range(0.0, 3.0) = 1.8;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.92;

void fragment() {
	float luma = 0.5;
	if (use_albedo_texture) {
		vec3 source = texture(albedo_texture, UV).rgb;
		luma = dot(source, vec3(0.299, 0.587, 0.114));
	}
	float detail = clamp(0.5 + (luma - 0.5) * detail_contrast, 0.0, 1.0);
	// Rückseiten (offene Unterseite) etwas dunkler, damit sie nicht als Loch leuchten.
	float back = FRONT_FACING ? 1.0 : 0.55;
	ALBEDO = rock_color.rgb * (0.45 + detail) * back;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}

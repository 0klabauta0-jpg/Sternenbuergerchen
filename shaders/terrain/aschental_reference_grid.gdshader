shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform float cell_size = 1.0;
uniform float local_lift = 0.01;
uniform vec4 line_color : source_color = vec4(0.33, 0.19, 0.13, 0.22);
varying vec2 plane;
varying float upwards;

void vertex() {
	plane = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / cell_size;
	upwards = NORMAL.y;
	VERTEX.y += local_lift;
}

void fragment() {
	// Two staggered rows are the same axial lattice used by HexGrid.
	vec2 period = vec2(1.0, 1.73205080757);
	vec2 a = mod(plane + period * 0.5, period) - period * 0.5;
	vec2 b = mod(plane, period) - period * 0.5;
	vec2 local = dot(a, a) < dot(b, b) ? a : b;
	float edge = 0.5 - max(abs(local.x), max(
		abs(dot(local, vec2(0.5, 0.86602540378))),
		abs(dot(local, vec2(-0.5, 0.86602540378)))));
	float pixel = max(length(fwidth(plane)), 0.0001);
	float line = 1.0 - smoothstep(pixel * 0.05, pixel * 0.65, edge);
	float legibility = (1.0 - smoothstep(0.24, 0.45, pixel)) * smoothstep(0.4, 0.9, upwards);
	ALBEDO = line_color.rgb;
	ALPHA = line_color.a * line * legibility;
}

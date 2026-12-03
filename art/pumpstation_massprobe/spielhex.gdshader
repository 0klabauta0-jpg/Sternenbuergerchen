shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 ink : source_color = vec4(0.30,0.125,0.065,0.62);
uniform float cell_size = 1.0;
uniform vec2 mark_a;
uniform vec2 mark_b;
varying vec3 world_pos;
varying vec3 terrain_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	terrain_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	// Two interlaced lattices are the even and odd rows of the game's pointy-top axial grid.
	float radius = cell_size / sqrt(3.0);
	vec2 period = radius * vec2(sqrt(3.0), 3.0);
	vec2 a = mod(world_pos.xz + 0.5 * period, period) - 0.5 * period;
	vec2 b = mod(world_pos.xz, period) - 0.5 * period;
	vec2 delta = dot(a,a) < dot(b,b) ? a : b;
	vec2 center = world_pos.xz - delta;
	vec2 local = abs(delta);
	vec2 side_normal = local.x >= dot(local,vec2(0.5, 0.8660254)) ? vec2(1.,0.) : vec2(0.5,0.8660254);
	float edge_distance = 0.5 * period.x - dot(local, side_normal);
	float meter_per_pixel = max(length(dFdx(world_pos.xz)),length(dFdy(world_pos.xz)));
	float edge_width = max(length(vec2(dFdx(edge_distance), dFdy(edge_distance))), 0.001);
	float half_stroke = max(0.008, 0.45 * edge_width);
	float coverage = 1.0 - smoothstep(max(0.0,half_stroke - 0.45 * edge_width), half_stroke + 0.6 * edge_width, edge_distance);
	float pixel_span = (2.0 * radius) / max(meter_per_pixel,0.0001);
	float contrast = smoothstep(2.0,5.0,pixel_span) * mix(0.46, 1.0, smoothstep(4.,15.,pixel_span));
	float walkable = smoothstep(0.33,0.74,normalize(terrain_normal).y);
	ALBEDO = ink.rgb;
	ALPHA = ink.a * coverage * contrast * walkable;
	if (distance(center,mark_a)<0.02 || distance(center,mark_b)<0.02) {
		ALBEDO = distance(center,mark_a)<0.02 ? vec3(0.35,0.84,0.78) : vec3(0.95,0.68,0.32);
		ALPHA = max(0.065, coverage*0.94) * walkable;
	}
}

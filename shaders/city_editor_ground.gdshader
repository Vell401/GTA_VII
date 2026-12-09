shader_type spatial;
render_mode cull_back;

uniform bool show_grid = true;
uniform float grid_step = 1.0;
uniform bool coastal_ground = false;
varying vec2 world_xz;

#include "res://shaders/site_noise.gdshaderinc"

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float line_at(vec2 p) {
	vec2 width = max(fwidth(p), vec2(.0001));
	vec2 edge = abs(fract(p + .5) - .5) / width;
	return (1.0 - smoothstep(.1, 1.05, min(edge.x, edge.y))) * (1.0 - smoothstep(.12, .55, max(width.x, width.y)));
}

void fragment() {
	vec3 earth = vec3(.145, .158, .147);
	float ink = show_grid ? max(.14 * line_at(world_xz / grid_step), .32 * line_at(world_xz / (grid_step * 10.0))) : 0.0;
	if (coastal_ground) {
		vec2 p = world_xz;
		float variation = site_noise(p * .025) * .72 + site_noise(p * .12) * .28;
		float grain = site_noise(p * 4.7) - .5;
		float planted = smoothstep(.33, .77, variation);
		vec3 sand = vec3(.31, .257, .165);
		vec3 scrub = vec3(.215, .255, .129);
		earth = mix(sand, scrub, planted * .82) + grain * .014;
		ink *= .22;
	}
	ALBEDO = mix(earth, vec3(.40, .445, .433), ink);
	ROUGHNESS = .97;
}

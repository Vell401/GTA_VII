shader_type spatial;
render_mode cull_back;

uniform sampler2D shore_distance : repeat_disable, filter_linear;
uniform vec4 shore_region;
uniform float shore_metres = 0.;

uniform bool show_grid = true;
uniform float grid_step = 1.0;
uniform bool coastal_ground = false;
uniform bool sculpted_ground = false;
varying vec2 world_xz;
varying float elevation;
varying float slope;

#include "res://shaders/site_noise.gdshaderinc"

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_xz = world.xz;
	elevation = world.y;
	slope = 1.0 - clamp((MODEL_NORMAL_MATRIX * NORMAL).y, 0.0, 1.0);
}

#include "res://shaders/shore_color.gdshaderinc"

float line_at(vec2 p) {
	vec2 width = max(fwidth(p), vec2(.0001));
	vec2 edge = abs(fract(p + .5) - .5) / width;
	return (1.0 - smoothstep(.1, 1.05, min(edge.x, edge.y))) * (1.0 - smoothstep(.12, .55, max(width.x, width.y)));
}

void fragment() {
	vec3 earth = vec3(.145, .158, .147);
	float ink = show_grid ? max(.14 * line_at(world_xz / grid_step), .32 * line_at(world_xz / (grid_step * 10.0))) : 0.0;
	if (sculpted_ground) {
		vec2 p = world_xz;
		float coarse = site_noise(p * .032);
		float scrub = site_noise(p * .158 + coarse * 1.8);
		float growth = smoothstep(.29, .72, coarse * .64 + scrub * .36);
		vec3 soil = mix(vec3(.274, .193, .115), vec3(.38, .302, .19), scrub);
		vec3 grass = mix(vec3(.106, .151, .058), vec3(.225, .257, .104), scrub);
		float rock = smoothstep(.057, .32, slope + .09 * (scrub - .5));
		vec2 face = p + vec2(.37, .88) * elevation;
		float detail = 1.0 - smoothstep(.02, .26, length(fwidth(face)));
		float grit = (site_noise(face * 7.3) - .5) * detail;
		float layers = site_noise(vec2(dot(p, vec2(.19, .23)), elevation * 1.69 + scrub));
		vec3 stone = mix(vec3(.142, .113, .096), vec3(.358, .28, .204), layers);
		earth = mix(mix(soil, grass, growth), stone, rock) + grit * .045;
		earth *= .95 + site_noise(face * 1.5) * .1;
		ink *= .54;
		if (shore_metres > 0. && elevation < .57) {
			vec2 uv = (world_xz - shore_region.xy) / shore_region.zw;
			float d = texture(shore_distance, uv).r * shore_metres;
			if (d < 7.5) {
				earth = mix(dune_colour(earth, world_xz, elevation), earth, smoothstep(1.8, 7.5, d));
			}
		}
	} else if (coastal_ground) {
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

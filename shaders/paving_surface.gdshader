shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

// The scan supplies a grain mask; the palette supplies the surface colour.
uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float aggregate_metres = 1.0;
uniform float aggregate_amount = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile_metres = 2.0;
uniform float contrast = 1.0;
uniform float roughness = 0.9;
uniform float normal_strength = 0.4;
uniform vec2 slab_metres = vec2(0.0);
uniform vec2 half_joint = vec2(0.01);
uniform float stagger = 0.0;
uniform float slab_variation = 0.07;

#include "res://shaders/site_noise.gdshaderinc"

varying vec2 metres;

void vertex() {
	vec3 axis = abs(NORMAL.x) > 0.93 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
	metres = VERTEX.xz;
	if (abs(NORMAL.y) < 0.1) {
		metres = vec2(dot(VERTEX, TANGENT), dot(VERTEX, BINORMAL));
	}
}

// Area of the pixel footprint covered by the nearest joint, per axis.
vec2 joint_coverage(vec2 distance_m, vec2 half_width, vec2 footprint) {
	return clamp((half_width + 0.5 * footprint - distance_m) / footprint,
			vec2(0.0), min(vec2(1.0), 2.0 * half_width / footprint));
}

void fragment() {
	vec2 uv = metres / tile_metres;
	vec2 footprint = max(fwidth(metres), vec2(0.0001));
	float near_detail = 1.0 - smoothstep(0.035, 0.28, max(footprint.x, footprint.y));
	float grain = dot(texture(albedo_map, uv).rgb, vec3(0.299, 0.587, 0.114));
	float tone = 1.0 + (grain - 0.39) * contrast + (site_noise(metres * 0.13) - 0.5) * 0.12;
	vec2 slope = (texture(normal_map, uv).rg * 2.0 - 1.0) * normal_strength * near_detail;
	if (aggregate_amount > 0.0) {
		vec2 aggregate_uv = metres / aggregate_metres;
		tone += (texture(aggregate_map, aggregate_uv).g - 0.42) * aggregate_amount;
		slope += (texture(aggregate_normal, aggregate_uv).rg * 2.0 - 1.0)
				* (0.45 * aggregate_amount * near_detail);
	}
	float seam = 0.0;
	if (slab_metres.x > 0.0) {
		vec2 course = metres / slab_metres;
		course.x += mod(floor(course.y), 2.0) * stagger;
		vec2 nearest = (fract(course + 0.5) - 0.5) * slab_metres;
		vec2 fade = 1.0 - smoothstep(vec2(0.15), vec2(0.75), footprint / slab_metres);
		vec2 lines = joint_coverage(abs(nearest), half_joint, footprint);
		vec2 shoulder = joint_coverage(abs(nearest), 2.2 * half_joint, footprint) - lines;
		seam = max(lines.x * fade.x, lines.y * fade.y);
		slope -= 0.18 * sign(nearest) * shoulder * fade * near_detail;
		tone += (site_cell(floor(course)) - 0.5) * slab_variation * min(fade.x, fade.y);
		tone *= mix(1.0, 0.44, seam);
	}
	tone = clamp(tone, 0.15, 1.65);
	ALBEDO = tint.rgb * (OUTPUT_IS_SRGB ? pow(tone, 1.0 / 2.2) : tone);
	ROUGHNESS = clamp(roughness + (0.39 - grain) * 0.12 + seam * 0.03, 0.64, 0.99);
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	SPECULAR = 0.2;
}

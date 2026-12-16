shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

uniform sampler2D soil_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D thatch_map : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 thatch_rect;

#include "res://shaders/site_noise.gdshaderinc"

varying vec3 world_p;
varying vec2 soil_metres;
varying flat float side;

void vertex() {
	world_p = VERTEX;
	vec3 n = normalize(NORMAL);
	side = n.y <= 0.025 ? 1.0 : 0.0;
	if (side > 0.5) {
		TANGENT = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
		soil_metres = vec2(dot(VERTEX, TANGENT), VERTEX.y);
	} else {
		TANGENT = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
		soil_metres = VERTEX.xz;
	}
	BINORMAL = normalize(cross(TANGENT, n));
}

vec3 linear_colour(vec3 srgb) {
	return mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), srgb));
}

void fragment() {
	vec2 p = soil_metres;
	vec2 texels = p * 1.56;
	float grains = texture(soil_map, texels).g;
	float grain_bias = clamp((grains - 0.50) * 1.10, -0.28, 0.33);
	float pockets = site_noise(p * 2.47 + vec2(37.4, 17.9));
	float drifts = site_noise(p * 0.69 - vec2(8.9, 23.8));
	float small_detail = 1.0 - smoothstep(0.012, 0.085, max(length(dFdx(p)), length(dFdy(p))));
	vec2 paint = texture(thatch_map, (UV - thatch_rect.xy) * thatch_rect.zw).rg;
	vec4 litter = texture(litter_map, p * 1.48 + vec2(drifts - 0.5, pockets - 0.5) * 0.17);
	float crumbs = site_noise(p * vec2(13.0, 18.0) + vec2(5.5, -12.4));
	vec3 soil = mix(vec3(0.335, 0.292, 0.229), vec3(0.59, 0.54, 0.438),
			clamp(0.16 + 0.40 * pockets + 0.25 * drifts + 0.30 * crumbs + grain_bias, 0.0, 1.0));
	float dry_leaves = smoothstep(0.32, 0.78, litter.g) * (0.42 + 0.32 * pockets);
	vec3 thatch = mix(vec3(0.38, 0.446, 0.322), vec3(0.58, 0.546, 0.414), dry_leaves);
	thatch *= 0.59 + 0.69 * litter.r + 0.17 * drifts;
	float turf = smoothstep(0.05, 0.71, paint.r + (litter.r - 0.39) * 0.42
			+ (crumbs - 0.50) * 0.11) * (1.0 - side);
	float fallen_leaves = smoothstep(0.43, 0.73, litter.r + 0.18 * dry_leaves)
			* smoothstep(0.30, 0.72, 0.46 * crumbs + 0.35 * drifts + 0.20 * pockets);
	soil *= 0.98 + (1.0 - side) * (0.37 * fallen_leaves - 0.10 * (1.0 - litter.r));
	float contact = paint.g * (1.0 - side);
	vec3 srgb = mix(soil, thatch, turf * 0.86) * (1.0 - 0.22 * contact);
	vec2 grain_slope = (texture(soil_normal, texels).rg * 2.0 - 1.0) * 0.54;
	vec2 litter_slope = (litter.ba * 2.0 - 1.0) * 0.56;
	vec2 slope = mix(grain_slope, litter_slope, turf) * small_detail;
	ALBEDO = OUTPUT_IS_SRGB ? srgb : linear_colour(srgb);
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	AO = 0.97 - 0.25 * contact;
	AO_LIGHT_AFFECT = 0.33;
	ROUGHNESS = 0.96;
	SPECULAR = 0.14;
}

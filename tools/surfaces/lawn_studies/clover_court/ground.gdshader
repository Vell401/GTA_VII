shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/lawn_wear.gdshaderinc"

uniform sampler2D grass_colour : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D blades : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fine_soil : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D clover : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 world_p;
varying vec2 soil_metres;
varying flat float side;

float cell(vec2 at) {
	vec2 p = mod(at, 97.0);
	float seed = mod(p.x * 73.0 + p.y * 67.0 + 34.0, 509.0);
	return mod(seed * seed + 17.0 * seed + 139.0, 509.0) / 509.0;
}

float value_noise(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(cell(i), cell(i + vec2(1.0, 0.0)), w.x),
			mix(cell(i + vec2(0.0, 1.0)), cell(i + vec2(1.0)), w.x), w.y);
}

vec3 to_output(vec3 srgb, bool srgb_output) {
	return srgb_output ? srgb : mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), srgb));
}

void vertex() {
	world_p = VERTEX;
	vec3 n = normalize(NORMAL);
	side = n.y <= 0.025 ? 1.0 : 0.0;
	if (abs(n.y) < 0.10) {
		TANGENT = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
	} else {
		TANGENT = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
	}
	BINORMAL = normalize(cross(TANGENT, n));
	soil_metres = n.y < -0.9 ? VERTEX.xz : vec2(dot(VERTEX, TANGENT), VERTEX.y);
}

void fragment() {
	vec3 colour;
	vec2 slope = vec2(0.0);
	float cavity = 1.0;
	if (side > 0.5) {
		float mineral = texture(fine_soil, soil_metres * 2.7).g;
		float grains = value_noise(soil_metres * vec2(35.0, 62.0));
		colour = mix(vec3(0.19, 0.16, 0.13), vec3(0.36, 0.31, 0.24),
				clamp(0.83 * mineral + 0.49 * grains, 0.0, 1.0));
	} else {
		vec2 p = world_p.xz;
		float spread = value_noise(p * 0.44 + vec2(49.7, 18.3));
		float pockets = value_noise(p * 1.16 + vec2(-7.3, 5.1));
		float growth = 0.74 * spread + 0.26 * pockets;
		vec2 warp = vec2(pockets, value_noise(p * 0.77 + vec2(2.0, -8.7))) - 0.5;
		vec2 grass_uv = (p + 0.31 * warp) / 2.34;
		float scan = dot(texture(grass_colour, grass_uv).rgb, vec3(0.265, 0.62, 0.115));
		vec4 grass = texture(blades, (p + 0.09 * warp) / 0.72);
		vec3 meadow = mix(vec3(0.344, 0.390, 0.278), vec3(0.292, 0.404, 0.310),
				smoothstep(0.20, 0.75, growth));
		meadow = mix(meadow, vec3(0.47, 0.43, 0.31), 0.33 * grass.g * (1.0 - growth));
		meadow *= 0.75 + 0.48 * grass.r + 0.38 * (scan - 0.41);

		float wear = (1.0 - smoothstep(0.18, 0.42, growth))
				* smoothstep(0.29, 0.66, value_noise(p * 5.3 + 4.5));
		float mineral = texture(fine_soil, p * 1.9).g;
		vec3 loam = mix(vec3(0.264, 0.224, 0.173), vec3(0.393, 0.343, 0.273), mineral);
		meadow = mix(meadow, loam, wear * 0.53);

		vec2 leaf_uv = (p + 0.20 * warp) / 1.46;
		vec4 leaves = texture(clover, leaf_uv);
		vec3 shade = mix(vec3(0.247, 0.331, 0.267), vec3(0.399, 0.490, 0.387), leaves.r);
		shade = mix(shade, vec3(0.49, 0.55, 0.43), 0.44 * leaves.g);
		float leaf_coverage = leaves.a * 0.76 * smoothstep(0.24, 0.65, growth) * (1.0 - wear * 0.82);
		colour = mix(meadow, shade, leaf_coverage);

		float near_grass = 1.0 - smoothstep(0.012, 0.075, max(fwidth(p.x), fwidth(p.y)));
		vec2 grass_slope = (texture(grass_normal, grass_uv).rg * 2.0 - 1.0) * 0.27;
		grass_slope += (grass.ba * 2.0 - 1.0) * 0.39;
		vec2 leaflet_slope = vec2(
				leaves.b - texture(clover, leaf_uv + vec2(0.0025, 0.0)).b,
				leaves.b - texture(clover, leaf_uv + vec2(0.0, 0.0025)).b);
		slope = mix(grass_slope, leaflet_slope * 1.06, leaf_coverage) * near_grass;
		cavity = 0.90 + 0.10 * grass.r - 0.07 * leaf_coverage * (1.0 - leaves.b);
	}
	ALBEDO = to_output(colour, OUTPUT_IS_SRGB);
	if (side < 0.5) {
		float worn = worn_lawn_amount(UV);
		ALBEDO = worn_lawn_color(ALBEDO, worn, world_p.xz, OUTPUT_IS_SRGB);
		slope *= 1.0 - worn;
	}
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	AO = cavity;
	AO_LIGHT_AFFECT = 0.18;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}

shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.388, 0.533, 0.361, 1.0);
// The scan's red/green difference preserves living growth amongst older thatch.
uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D blade_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_map : repeat_enable, filter_linear_mipmap_anisotropic;

#include "res://shaders/site_noise.gdshaderinc"

varying vec3 world_p;
varying vec2 soil_metres;
varying flat float edge;

void vertex() {
	world_p = VERTEX;
	vec3 n = normalize(NORMAL);
	edge = n.y <= 0.025 ? 1.0 : 0.0;
	if (abs(n.y) < 0.1) {
		TANGENT = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
	} else {
		TANGENT = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
	}
	BINORMAL = normalize(cross(TANGENT, n));
	soil_metres = n.y < -0.9 ? VERTEX.xz : vec2(dot(VERTEX, TANGENT), VERTEX.y);
}

vec3 exposed_soil(vec2 metres) {
	float grains = texture(soil_map, metres * 2.7).g;
	float clods = site_noise(metres * vec2(29.0, 47.0));
	vec3 loam = mix(vec3(0.16, 0.115, 0.073), vec3(0.38, 0.285, 0.185),
			clamp(0.57 * clods + 0.9 * grains, 0.0, 1.0));
	vec2 strands = metres * vec2(37.0, 9.0);
	strands.x += 0.14 * sin(metres.y * 45.0 + metres.x * 2.5);
	vec2 local = fract(strands);
	float offset = (site_cell(floor(strands)) - 0.5) * 0.58;
	float distance_m = abs(local.x - 0.5 - offset * (0.5 + local.y)) / 37.0;
	float width = mix(0.0006, 0.0016, local.y);
	float pixel = max(fwidth(metres.x), 0.0001);
	float root = clamp((width + 0.5 * pixel - distance_m) / pixel, 0.0, min(1.0, 2.0 * width / pixel));
	root *= smoothstep(0.05, 0.28, local.y) * (1.0 - smoothstep(0.72, 0.98, local.y));
	return mix(loam, vec3(0.54, 0.43, 0.28), root * 0.68);
}

void fragment() {
	vec3 colour;
	vec2 slope = vec2(0.0);
	float cavity = 1.0;
	if (edge > 0.5) {
		colour = exposed_soil(soil_metres);
	} else {
		vec2 p = world_p.xz;
		float broad = site_noise(p * 0.21 + vec2(3.41, 5.2));
		float tussocks = site_noise(p * 0.77 + vec2(-6.3, 1.18));
		vec2 warp = vec2(broad, tussocks) - 0.5;
		vec2 field_uv = (p + 0.44 * warp) / 2.7;
		vec3 field = texture(albedo_map, field_uv).rgb;
		float growth = smoothstep(-0.085, -0.022, field.g - field.r);
		float damp = smoothstep(0.22, 0.76, 0.57 * broad + 0.27 * growth + 0.16 * tussocks);

		vec3 base = OUTPUT_IS_SRGB ? tint.rgb : 1.055 * pow(tint.rgb, vec3(1.0 / 2.4)) - 0.055;
		vec3 olive = base * vec3(1.31, 0.99, 0.69);
		vec3 fresh = base * vec3(0.66, 0.78, 0.68);
		vec3 sage = base * vec3(1.07, 1.06, 1.03);
		vec3 sward = mix(olive, fresh, damp);
		sward = mix(sward, sage, 0.13 + 0.34 * tussocks);

		// Adjacent passes lay the leaves in opposite directions, with soft wandering edges.
		float across = dot(p, vec2(0.894, 0.448)) + 0.28 * broad + 0.10 * tussocks;
		float pass = sin(across * 2.18);
		float mow = (smoothstep(-0.69, 0.69, pass) - 0.5) * (0.09 + 0.07 * broad);
		float pixel = max(fwidth(p.x), fwidth(p.y));
		mow *= 1.0 - smoothstep(0.25, 1.05, pixel);

		vec2 leaf_uv = (p + 0.13 * warp) / 0.72;
		vec4 leaf = texture(blade_map, leaf_uv);
		float straw = smoothstep(0.36, 0.85, leaf.g) * (0.29 + 0.24 * (1.0 - damp));
		sward = mix(sward, base * vec3(1.58, 1.12, 0.88), straw);
		float lightness = dot(sward, vec3(0.2126, 0.7152, 0.0722));
		sward = mix(vec3(lightness), sward, 0.61);
		float undergrowth = dot(field, vec3(0.29, 0.58, 0.13)) - 0.38;
		colour = sward * (0.59 + 0.84 * leaf.r) * (1.0 + mow + 0.50 * undergrowth);
		float near_leaf = 1.0 - smoothstep(0.012, 0.07, pixel);
		slope = ((leaf.ba * 2.0 - 1.0) * 0.84
				+ (texture(normal_map, field_uv).rg * 2.0 - 1.0) * 0.25) * near_leaf;
		cavity = 0.79 + 0.21 * leaf.r;
	}
	ALBEDO = OUTPUT_IS_SRGB ? colour : mix(colour / 12.92, pow((colour + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), colour));
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	AO = cavity;
	AO_LIGHT_AFFECT = 0.28;
	ROUGHNESS = edge > 0.5 ? 0.96 : 0.91;
	SPECULAR = 0.16;
}

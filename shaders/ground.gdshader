shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D grass_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bluff_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bluff_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 world_position;
varying float rock_slope;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rock_slope = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
	vec3 along = abs(NORMAL.x) > 0.98 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	if (world_position.x < -1840.0 && world_position.z > -80.0 && world_position.z < 620.0 && rock_slope > 0.12) {
		along = vec3(0.0, 0.0, 1.0);
	}
	TANGENT = normalize(along - NORMAL * dot(along, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 rotated = vec2(p.x * 0.87 + p.y * 0.49, p.y * 0.87 - p.x * 0.49);
	float soil = texture(grass_map, p * 0.021).r;
	float macro = texture(grass_map, rotated * 0.048 + 0.31).r;
	if (OUTPUT_IS_SRGB) {
		soil = pow(soil, 2.2);
		macro = pow(macro, 2.2);
	}
	macro = macro * 0.59 + soil * 0.41;
	float near_view = 1.0 - smoothstep(75.0, 420.0, length(VERTEX));
	vec2 uv = p * 0.58 + vec2(macro * 0.23, macro * 0.35);
	float grass = texture(grass_map, uv).r;
	float sand = texture(sand_map, p * 0.46 + vec2(0.13, 0.39) * soil).r;
	if (OUTPUT_IS_SRGB) {
		grass = pow(grass, 2.2);
		sand = pow(sand, 2.2);
	}
	float grass_grain = mix(0.66, 1.34, smoothstep(0.040, 0.235, grass));
	float sand_grain = mix(0.71, 1.30, smoothstep(0.055, 0.30, sand));
	float strand = clamp(COLOR.a + (macro - 0.16) * 2.6 * COLOR.a * (1.0 - COLOR.a), 0.0, 1.0);
	float breakup = mix(0.76, 1.16, smoothstep(0.075, 0.24, macro));
	float dry = smoothstep(0.16, 0.30, macro) * (1.0 - strand);
	float moisture = (1.0 - smoothstep(0.43, 2.9, world_position.y + (soil - 0.15) * 2.8)) * strand;
	// At grazing angles MSAA can extrapolate vertex color beyond its range.
	vec3 tint = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
	vec3 terrain_color = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	float dunes = smoothstep(185.0, 256.0, p.x) * (1.0 - smoothstep(700.0, 775.0, p.x));
	dunes *= 1.0 - smoothstep(-1180.0, -1141.0, p.y);
	float exposed_sand = dunes * smoothstep(0.145, 0.25, macro) * (1.0 - strand) * 0.64;
	vec3 dune_sand = OUTPUT_IS_SRGB ? vec3(0.73, 0.62, 0.46) : vec3(0.50, 0.36, 0.20);
	terrain_color = mix(terrain_color, dune_sand, exposed_sand);
	if (OUTPUT_IS_SRGB) {
		// Keep the diffuse highlights inside the Compatibility framebuffer's range.
		terrain_color *= mix(1.0, 0.84, strand);
	}
	vec3 response = mix(vec3(1.0), vec3(1.19, 1.026, 0.91), dry);
	response *= mix(vec3(1.0), vec3(0.60, 0.61, 0.62), moisture);
	response *= breakup * mix(1.0, mix(grass_grain, sand_grain, strand), near_view * 0.82);
	ALBEDO = terrain_color * (OUTPUT_IS_SRGB ? pow(response, vec3(0.63)) : response);
	NORMAL_MAP = mix(texture(grass_normal, uv).rgb, texture(sand_normal, p * 0.46).rgb, strand);
	NORMAL_MAP_DEPTH = near_view * mix(0.60, 0.35, strand);
	if (p.x < -1840.0 && p.y > -80.0 && p.y < 620.0 && rock_slope > 0.12) {
		float margin = smoothstep(-80.0, -56.0, p.y) * (1.0 - smoothstep(590.0, 620.0, p.y));
		vec2 face = vec2(p.y + p.x * 0.18, -world_position.y + p.x * 0.10);
		vec2 warp = texture(bluff_normal, face * 0.026).xy - 0.5;
		vec2 face_uv = face * vec2(0.102, 0.124) + warp * 0.22;
		vec3 small = texture(bluff_map, face_uv).rgb;
		vec3 large = texture(bluff_map, mat2(vec2(0.92, 0.39), vec2(-0.39, 0.92)) * face * 0.036 + 0.37).rgb;
		vec3 rock = mix(small, large, 0.40) * vec3(1.22, 1.26, 1.29);
		float tide = smoothstep(2.0, 9.5, world_position.y + warp.x * 3.0);
		rock *= mix(0.69, 1.0, tide);
		float exposed = smoothstep(0.12, 0.60, rock_slope) * margin;
		ALBEDO = mix(ALBEDO, rock, exposed);
		NORMAL_MAP = mix(NORMAL_MAP, texture(bluff_normal, face_uv).xyz, exposed);
		NORMAL_MAP_DEPTH = mix(NORMAL_MAP_DEPTH, 0.66, exposed);
	}
	ROUGHNESS = 0.90 - moisture * 0.21;
	SPECULAR = 0.18 + moisture * 0.12;
}

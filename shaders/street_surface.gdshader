shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D diffuse_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.37, 0.39, 0.41);
uniform float texel_scale = 0.43;
uniform float normal_depth = 0.52;
uniform float tone_detail = 0.42;
uniform float rough = 0.88;
uniform bool vertex_tint = false;
uniform bool concrete_walk = false;
uniform bool carriageway = false;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 a = abs(NORMAL.x) > 0.93 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(a - NORMAL * dot(a, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = world_position.xz;
	vec2 crossed = vec2(p.x * 0.82 + p.y * 0.57, p.y * 0.82 - p.x * 0.57);
	vec3 grain = texture(diffuse_map, p * texel_scale).rgb;
	float medium = texture(diffuse_map, crossed * texel_scale * 0.13 + vec2(0.41, 0.58)).r;
	float detail = dot(grain, vec3(0.29, 0.57, 0.14));
	if (OUTPUT_IS_SRGB) {
		detail = pow(detail, 2.2);
		medium = pow(medium, 2.2);
	}
	float normalized_grit = 0.73 + 0.70 * smoothstep(0.040, 0.24, detail);
	float distance_factor = 1.0 - smoothstep(45.0, 320.0, length(VERTEX));
	float variation = mix(0.86, 1.19, smoothstep(0.055, 0.23, medium));
	float worn = 0.0;
	vec3 base = tint;
	if (vertex_tint) {
		vec3 vertex_color = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
		base *= OUTPUT_IS_SRGB ? vertex_color : pow(vertex_color, vec3(2.2));
	}
	if (concrete_walk) {
		vec2 slabs = p / 1.64;
		vec2 joint_dist = abs(fract(slabs + 0.5) - 0.5);
		float joint = min(joint_dist.x, joint_dist.y);
		float antialias = min(0.035, length(fwidth(slabs)) * 0.75);
		float seam = 1.0 - smoothstep(0.005, 0.012 + antialias, joint);
		float arris = smoothstep(0.009, 0.018, joint) * (1.0 - smoothstep(0.022, 0.038 + antialias, joint));
		float panel = fract(dot(floor(slabs), vec2(0.3183, 0.7549)));
		variation *= (0.94 + 0.13 * panel) * (1.0 + (arris * 0.075 - seam * 0.35) * distance_factor);
	}
	if (carriageway && UV2.y > 0.0) {
		// RoadBuilder supplies lateral position, wear eligibility, half-width and lane count.
		float lane = (UV.x + 1.0) * UV2.y * 0.5;
		float wheel = abs(abs(fract(lane) - 0.5) - 0.16);
		float traffic = 1.0 - smoothstep(0.035, 0.155, wheel);
		float gutter = 1.0 - smoothstep(0.02, 0.48, (1.0 - abs(UV.x)) * UV2.x);
		vec2 repairs = crossed * vec2(0.19, 0.105) + vec2(medium * 0.051);
		vec2 cell = floor(repairs);
		float chance = fract(dot(cell, vec2(0.3183, 0.7109)));
		vec2 patch = abs(fract(repairs) - vec2(0.48, 0.5));
		float rim = max(patch.x, patch.y);
		float filled = (1.0 - smoothstep(0.36, 0.385, rim)) * step(0.78, chance);
		float seal = filled * smoothstep(0.33, 0.358, rim);
		worn = traffic * (0.32 + smoothstep(0.052, 0.19, medium) * 0.68) * distance_factor * UV.y;
		variation *= 1.0 - worn * 0.19 + (gutter * 0.14 - filled * 0.091 - seal * 0.081) * distance_factor;
	}
	float tone = variation * mix(1.0, normalized_grit, tone_detail * (0.26 + 0.74 * distance_factor));
	ALBEDO = base * (OUTPUT_IS_SRGB ? pow(tone, 0.62) : tone);
	ROUGHNESS = clamp(rough + (0.2 - detail) * 0.24 - worn * 0.19, 0.66, 0.97);
	vec2 relief = (texture(normal_map, p * texel_scale).rg * 2.0 - 1.0) * normal_depth * distance_factor;
	NORMAL = normalize(NORMAL + relief.x * TANGENT + relief.y * BINORMAL);
	SPECULAR = 0.17 + worn * 0.07;
}

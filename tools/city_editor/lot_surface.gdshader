shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D diffuse_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform float texel_scale = 0.49;
uniform float normal_depth = 0.45;
uniform float tone_detail = 0.65;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 axis = abs(NORMAL.x) > 0.93 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = world_position.xz * texel_scale;
	vec2 crossed = vec2(p.x * 0.82 + p.y * 0.57, p.y * 0.82 - p.x * 0.57);
	float grain = dot(texture(diffuse_map, p).rgb, vec3(0.29, 0.57, 0.14));
	float medium = texture(diffuse_map, crossed * 0.13 + vec2(0.41, 0.58)).r;
	if (OUTPUT_IS_SRGB) {
		grain = pow(grain, 2.2);
		medium = pow(medium, 2.2);
	}
	float near_detail = 1.0 - smoothstep(45.0, 320.0, length(VERTEX));
	float grit = 0.73 + 0.70 * smoothstep(0.040, 0.24, grain);
	float tone = mix(0.86, 1.19, smoothstep(0.055, 0.23, medium));
	tone *= mix(1.0, grit, tone_detail * (0.26 + 0.74 * near_detail));
	ALBEDO = tint * (OUTPUT_IS_SRGB ? pow(tone, 0.62) : tone);
	ROUGHNESS = clamp(0.88 + (0.2 - grain) * 0.24, 0.66, 0.97);
	vec2 relief = (texture(normal_map, p).rg * 2.0 - 1.0) * normal_depth * near_detail;
	NORMAL = normalize(NORMAL + relief.x * TANGENT + relief.y * BINORMAL);
	SPECULAR = 0.17;
}

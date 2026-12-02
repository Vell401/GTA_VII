shader_type spatial;
render_mode diffuse_burley;

uniform float stone_scale = 1.0;
uniform sampler2D stone_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_position;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(147.37, 264.13))) * 43285.42);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 axis = vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = world_position.xz * vec2(1.03, 1.72) / stone_scale;
	vec2 footprint = fwidth(p);
	p.x += mod(floor(p.y), 2.0) * 0.5;
	vec2 tile = floor(p);
	vec2 edge = min(fract(p), 1.0 - fract(p));
	vec2 joints = 1.0 - smoothstep(vec2(0.013), vec2(0.018) + footprint, edge);
	float grout = max(joints.x, joints.y);
	float definition = 1.0 - smoothstep(0.06, 0.45, length(footprint));
	float wear = grain(tile);
	vec2 stone_uv = world_position.xz * 0.83;
	float texture_value = texture(stone_map, stone_uv).r;
	if (OUTPUT_IS_SRGB) {
		texture_value = pow(texture_value, 2.2);
	}
	float closeup = 1.0 - smoothstep(45.0, 185.0, length(VERTEX));
	float mottling = mix(0.80, 1.21, smoothstep(0.075, 0.28, texture_value));
	float stone = (0.90 + wear * 0.14 - grout * 0.27 * definition) * mix(1.0, mottling, closeup);
	vec3 tint = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
	ALBEDO = OUTPUT_IS_SRGB ? tint * pow(stone, 0.63) : pow(tint, vec3(2.2)) * stone;
	vec2 slope = (texture(stone_normal, stone_uv).rg * 2.0 - 1.0) * 0.35 * closeup;
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	ROUGHNESS = 0.88 - wear * 0.085 + grout * 0.06;
	SPECULAR = 0.18;
}

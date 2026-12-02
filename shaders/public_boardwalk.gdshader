shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D grain_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 wood_light : source_color = vec3(0.64, 0.51, 0.40);
uniform vec3 wood_dark : source_color = vec3(0.39, 0.32, 0.28);

float variation(float row) {
	return fract(sin(16.79 + row * 42.39) * 15748.913);
}

void fragment() {
	vec2 p = UV / vec2(0.205, 2.92);
	vec2 footprint = fwidth(p);
	float row = floor(p.x);
	float seed = variation(row);
	p.y += seed;
	vec2 seam = min(fract(p), 1.0 - fract(p));
	vec2 crease = 1.0 - smoothstep(vec2(0.006, 0.001), vec2(0.024, 0.004) + footprint, seam);
	float joints = max(crease.x, crease.y) * (1.0 - smoothstep(0.10, 0.55, length(footprint)));
	vec2 grain_uv = UV * vec2(2.48, 0.53) + vec2(seed, 0.128);
	float grain = texture(grain_map, grain_uv).r;
	float patina = texture(grain_map, UV * vec2(0.072, 0.052) + vec2(0.32)).r;
	if (OUTPUT_IS_SRGB) {
		grain = pow(grain, 2.2);
		patina = pow(patina, 2.2);
	}
	float faded = smoothstep(0.08, 0.28, patina);
	float board = 0.20 + seed * 0.40 + variation(floor(p.y) * 11.8 + row) * 0.18 + faded * 0.18;
	vec3 wood = mix(wood_dark, wood_light, board);
	float texture_contrast = mix(0.77, 1.18, smoothstep(0.065, 0.31, grain));
	float tone = texture_contrast * (1.0 - joints * 0.39);
	vec2 screw_distance = vec2((seam.x - 0.20) * 0.205, (seam.y - 0.011) * 2.92);
	float screw = 1.0 - smoothstep(0.003, 0.007, length(screw_distance));
	float nearby = 1.0 - smoothstep(10.0, 24.0, length(VERTEX));
	ALBEDO = wood * (OUTPUT_IS_SRGB ? pow(tone, 0.63) : tone) * (1.0 - screw * nearby * 0.44);
	ROUGHNESS = 0.76 + faded * 0.14;
	NORMAL_MAP = texture(grain_normal, grain_uv).rgb;
	NORMAL_MAP_DEPTH = 0.42 * (1.0 - smoothstep(34.0, 155.0, length(VERTEX)));
	SPECULAR = 0.19;
}

shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D grain_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 honey : source_color = vec3(0.62, 0.44, 0.29);
uniform vec3 weathered : source_color = vec3(0.36, 0.32, 0.26);
uniform bool rotate_boards = false;
varying vec2 world_xz;

float random_row(float value) {
	return fract(sin(value * 43.39) * 15748.913);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 xy = rotate_boards ? world_xz.yx : world_xz;
	vec2 deck = xy / vec2(0.195, 3.64);
	float row = floor(deck.x);
	float row_seed = random_row(row);
	deck.y += row_seed;
	vec2 crease = min(fract(deck), 1.0 - fract(deck));
	vec2 coverage = fwidth(deck);
	vec2 edge = 1.0 - smoothstep(vec2(0.001), vec2(0.032, 0.004) + coverage, crease);
	edge *= 1.0 - smoothstep(vec2(0.14), vec2(0.62), coverage);
	vec2 grain_uv = xy * vec2(1.90, 0.54) + vec2(row_seed * 0.4, 0.51);
	float local_wood = texture(grain_map, grain_uv).r;
	float knots = texture(grain_map, xy * vec2(8.7, 0.17) + vec2(0.7, row_seed)).r;
	float climate = texture(grain_map, xy * 0.042).r;
	vec3 wood = mix(weathered, honey, 0.31 + row_seed * 0.54 + climate * 0.10);
	wood *= mix(0.84, 1.27, smoothstep(0.05, 0.34, local_wood * 0.76 + knots * 0.24));
	ALBEDO = wood * (1.0 - 0.54 * max(edge.x, edge.y));
	ROUGHNESS = 0.87;
	NORMAL_MAP = texture(grain_normal, grain_uv).rgb;
	NORMAL_MAP_DEPTH = 0.39 * (1.0 - smoothstep(0.065, 0.28, length(fwidth(grain_uv))));
	SPECULAR = 0.18;
}

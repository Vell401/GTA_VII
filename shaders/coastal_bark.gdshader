shader_type spatial;
render_mode diffuse_burley;

uniform bool palm = false;
varying vec3 wood_position;

void vertex() {
	wood_position = VERTEX;
}

float bark_hash(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float bark_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 part = fract(position);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(bark_hash(cell), bark_hash(cell + vec2(1.,0.)), part.x),
			mix(bark_hash(cell + vec2(0.,1.)), bark_hash(cell + vec2(1.)), part.x), part.y);
}

void fragment() {
	vec3 p = wood_position;
	// Two oblique projections keep vertical bark continuous around a curved trunk.
	float circum = p.x * 0.81 + p.z * 1.33;
	float mottle = bark_noise(vec2(circum * 9.0, p.y * 1.74));
	float grain = bark_noise(vec2((circum + p.y * 0.047) * 64.0, p.y * 2.6));
	vec3 base = mix(vec3(0.26, 0.225, 0.18), vec3(0.56, 0.49, 0.37), mottle);
	if (palm) {
		float band = p.y * 5.2 + mottle * 0.97 + 0.23 * sin(1.3 * p.y);
		float resolution = 1.0 - smoothstep(0.16, 0.52, fwidth(band));
		float edge = smoothstep(0.55, 0.91, fract(band)) - smoothstep(0.91, 1.0, fract(band));
		base *= 1.0 - edge * resolution * 0.18;
		base += 0.042 * smoothstep(0.04, 0.17, fract(band)) * (1.0 - smoothstep(0.18, 0.49, fract(band))) * resolution;
	}
	base *= mix(0.78, 1.23, grain);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	ROUGHNESS = 0.91;
	SPECULAR = 0.16;
}


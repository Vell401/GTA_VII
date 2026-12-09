float site_cell(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(.1031, .1047, .1099));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float site_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(site_cell(i), site_cell(i + vec2(1.0, 0.0)), u.x),
			mix(site_cell(i + vec2(0.0, 1.0)), site_cell(i + vec2(1.0)), u.x), u.y);
}

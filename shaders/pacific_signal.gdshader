shader_type spatial;

global uniform float city_twilight;
uniform vec3 tint : source_color;
uniform bool lit;

varying vec2 panel;

void vertex() {
	panel = VERTEX.xy;
}

void fragment() {
	// Visible individual LED cups at arm's length, continuous colour at distance.
	vec2 grid = panel * 65.0;
	grid.x += 0.5 * mod(floor(grid.y), 2.0);
	float radius = length(fract(grid) - 0.5);
	float detail = 1.0 - smoothstep(0.18, 0.55, length(fwidth(panel)) * 65.0);
	float cup = 1.0 - smoothstep(0.29, 0.47, radius);
	float lens = mix(1.0, 0.28 + 1.55 * cup, detail);
	ROUGHNESS = 0.36;
	SPECULAR = 0.18;
	ALBEDO = vec3(0.006) + tint * lens * (lit ? 0.065 : 0.034);
	if (lit) {
		// Avoid blowing out the weaker channels under the ACES shoulder.
		float flux = OUTPUT_IS_SRGB ? 0.92 : 1.22;
		EMISSION = tint * lens * flux * mix(1.0, 0.88, city_twilight);
	}
}

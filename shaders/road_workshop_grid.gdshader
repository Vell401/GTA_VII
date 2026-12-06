shader_type spatial;
render_mode cull_back;

uniform vec4 board : source_color = vec4(0.31, 0.395, 0.405, 1.0);
uniform vec4 ink : source_color = vec4(0.53, 0.625, 0.61, 1.0);
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float grid_line(vec2 p) {
	vec2 width = max(fwidth(p), vec2(0.0001));
	vec2 distance_to_line = abs(fract(p + 0.5) - 0.5) / width;
	return (1.0 - smoothstep(0.0, 1.15, min(distance_to_line.x, distance_to_line.y)))
		* (1.0 - smoothstep(0.14, 0.6, max(width.x, width.y)));
}

void fragment() {
	float line = max(grid_line(world_xz / 4.0) * 0.14, grid_line(world_xz / 32.0) * 0.38);
	ALBEDO = mix(board.rgb, ink.rgb, line);
	ROUGHNESS = 0.97;
}

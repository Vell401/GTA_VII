shader_type spatial;
render_mode cull_disabled;

global uniform float city_twilight;
varying float eye_distance;

void vertex() {
	eye_distance = distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tint * 0.76;
	ROUGHNESS = 0.48;
	EMISSION = tint * (1.95 * city_twilight * (1.0 - smoothstep(54.0, 102.0, eye_distance)));
}

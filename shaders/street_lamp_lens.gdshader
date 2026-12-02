shader_type spatial;
render_mode diffuse_burley;

global uniform float city_twilight;
uniform vec3 lens_tint : source_color;
uniform float day_emission = 0.20;

void fragment() {
	ALBEDO = lens_tint;
	ROUGHNESS = 0.38;
	vec3 warm = OUTPUT_IS_SRGB ? vec3(1.0, 0.79, 0.57) : vec3(1.0, 0.58, 0.29);
	EMISSION = mix(lens_tint * day_emission, warm * 2.4, city_twilight);
}

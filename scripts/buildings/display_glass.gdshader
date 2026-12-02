shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

#include "res://shaders/street_reflections.gdshaderinc"
global uniform float city_twilight;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
	vec3 reflected = street_glass_reflection(world_position, reflect(-eye, n), city_twilight,
			1.0 - smoothstep(108.0, 165.0, distance(CAMERA_POSITION_WORLD, world_position)));
	float grazing = 1.0 - clamp(dot(eye, n), 0.0, 1.0);
	float fresnel = 0.12 + 0.68 * pow(grazing, 3.0);
	ALBEDO = coastal_output(reflected * vec3(0.92, 0.98, 1.0));
	ALPHA = fresnel;
}

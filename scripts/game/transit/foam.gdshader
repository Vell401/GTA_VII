shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

#include "res://shaders/site_noise.gdshaderinc"
#include "res://shaders/coastal_twilight.gdshaderinc"

global uniform float city_twilight;

void fragment() {
	vec2 p = vec2(UV.x * 2.8, UV.y * 21.0 + TIME * 1.2);
	float swell = site_noise(p + vec2(0.0, 0.11 * TIME)) - 0.5;
	float bubbles = site_noise(6.6 * p + swell * 2.0);
	float edge = abs(UV.x + swell * 0.47);
	vec3 foam = mix(vec3(0.72, 0.94, 0.97), TWILIGHT_FOAM, city_twilight);
	ALBEDO = coastal_output(foam);
	ALPHA = COLOR.a * clamp(0.12 + 0.70 * bubbles + 0.72 * swell, 0.0, 0.9)
			* (1.0 - smoothstep(0.25, 1.0, edge));
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/coastal_twilight.gdshaderinc"

global uniform float city_twilight;
uniform sampler2D wave_field : repeat_enable, filter_linear_mipmap;

void fragment() {
	float run = UV.y;
	vec3 foam = texture(wave_field, UV * vec2(1.7, 4.2) + vec2(0.0, -TIME * 0.036)).rgb - 0.5;
	vec2 cells = texture(wave_field, UV * vec2(4.3, 10.8) - vec2(TIME * 0.009, TIME * 0.08)).rb - 0.5;
	float lateral = abs(UV.x - 0.5 + foam.r * 0.025);
	float fork = 0.122 + run * 0.31 + foam.b * (0.008 + run * 0.057);
	float line = 1.0 - smoothstep(0.012, 0.038 + run * 0.048, abs(lateral - fork));
	float pulse = smoothstep(-0.25, 0.30, foam.b + cells.y);
	float churning = 1.0 - smoothstep(0.045, 0.145 + 0.18 * run, lateral);
	churning *= 1.0 - smoothstep(0.12, 0.87, run);
	float translucency = (line * (0.22 + 0.65 * pulse) + churning * 0.77) * (1.0 - smoothstep(0.25, 1.0, run));
	float bubbles = smoothstep(-0.27, 0.3, cells.y + foam.r);
	vec3 day = mix(vec3(0.26, 0.57, 0.55), vec3(0.88, 0.94, 0.86), bubbles);
	vec3 dusk = mix(vec3(0.038, 0.078, 0.092), TWILIGHT_FOAM, bubbles);
	ALBEDO = mix(day, coastal_output(dusk), city_twilight);
	ALPHA = clamp(translucency * (0.77 + 0.72 * foam.b + 0.35 * cells.x), 0.0, 0.94);
}

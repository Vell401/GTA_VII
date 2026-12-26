shader_type spatial;
render_mode depth_draw_never, cull_back, diffuse_burley, specular_disabled;

#include "res://shaders/site_noise.gdshaderinc"

uniform vec3 pitch : source_color = vec3(.127, .181, .183);
uniform vec3 yellow : source_color = vec3(.967, .633, .079);
uniform vec3 chalk : source_color = vec3(.958, .924, .818);

float stroke(float offset, float radius, float aa) {
	return 1. - smoothstep(radius - aa, radius + aa, abs(offset));
}

float dash(float value, float period, float half_width, float aa) {
	return stroke(mod(value + period * .5, period) - period * .5, half_width, aa);
}

float block(vec2 p, vec2 half_size, float aa) {
	vec2 d = abs(p) - half_size;
	return 1. - smoothstep(-aa, aa, max(d.x, d.y));
}

// Split strokes leave the same stencil bridges as the warehouse numerals.
float numeral(vec2 p, int n, float aa) {
	int mask = 63;
	if (n == 1) mask = 6;
	if (n == 2) mask = 91;
	if (n == 3) mask = 79;
	if (n == 4) mask = 102;
	if (n == 5) mask = 109;
	if (n == 6) mask = 125;
	if (n == 7) mask = 7;
	if (n == 8) mask = 127;
	if (n == 9) mask = 111;
	int horizontal = abs(p.y) < .24 ? 64 : (p.y > 0. ? 1 : 8);
	int vertical = p.x > 0. ? (p.y > 0. ? 2 : 4) : (p.y > 0. ? 32 : 16);
	float bar = (mask & horizontal) != 0 ? block(vec2(p.x, mod(p.y + .24, .48) - .24), vec2(.236, .067), aa) : 0.;
	float side = (mask & vertical) != 0 ? block(abs(p) - vec2(.244, .24), vec2(.067, .144), aa) : 0.;
	return max(bar, side) * stroke(p.y, .58, aa);
}

float number(vec2 p, int slot, float aa) {
	if (abs(p.x) > .84 + aa || abs(p.y) > .6 + aa) return 0.;
	bool ones = p.x >= 0.;
	return numeral(vec2(abs(p.x) - .399, p.y) * vec2(ones ? 1. : -1., 1.), ones ? slot % 10 : slot / 10, aa);
}

float arrow(vec2 p, float aa) {
	float tail = block(p - vec2(0., -.4), vec2(.136, 1.25), aa);
	float tip = 1. - smoothstep(-aa, aa, max(abs(p.x) * 1.5 + p.y - 1.67, .28 - p.y));
	return max(tail, tip);
}

// The two rails on Marlin are at x = -25.7 and +2.6. Hatching follows the
// bogies on both sides. The trailer lanes run in opposite directions.
vec3 gantry(vec2 p, float aa) {
	p.x += 11.55;
	float rail = abs(abs(p.x) - 14.15);
	float safety = block(vec2(rail, p.y), vec2(1.43, 15.92), aa);
	float stripe = dash(p.y + abs(p.x) * .83, 1.29, .315, aa);
	float danger = max(stripe, stroke(rail - 1.352, .08, aa)) * safety;
	float limit = stroke(p.y, 16.8, aa);
	float lane = abs(p.x) - 5.56;
	float rubber = stroke(abs(lane) - .98, .21, aa) * limit * .21;
	float edge = max(stroke(abs(lane) - 2.71, .091, aa), stroke(abs(p.x) - 10.13, .104, aa));
	float mid = dash(p.y, 4.65, 1.36, aa) * stroke(p.x, .094, aa);
	float lines = max(edge, mid) * limit;
	vec2 way = vec2(-lane, p.y * sign(p.x));
	float guide = arrow(way - vec2(0., 8.3), aa);
	float stop = block(way + vec2(0., 11.55), vec2(2.48, .19), aa);
	float patch = block(way + vec2(0., 8.42), vec2(2.05, 1.71), aa);
	float num = number((way + vec2(0., 8.42)) / 1.92, 7, aa / 1.92);
	return vec3(max(max(safety, patch), rubber), max(danger, lines), max(num, max(guide, stop)));
}

vec3 stack_marks(vec2 p, int slot, float aa) {
	vec2 d = abs(p);
	float side = stroke(d.y - 2.78, .074, aa) * stroke(d.x, 6.46, aa);
	float end = stroke(d.x - 6.42, .074, aa) * stroke(d.y, 2.81, aa);
	float tab = max(block(d - vec2(5.76, 2.82), vec2(.79, .139), aa),
			block(d - vec2(6.43, 2.36), vec2(.125, .58), aa));
	float jamb = block(d - vec2(6.68, 0.), vec2(.31, .092), aa);
	float hatch = block(d - vec2(4.09, 3.247), vec2(.78, .28), aa)
			* dash(d.x + d.y * .76, .495, .132, aa);
	vec2 label = vec2(p.x * sign(p.y), 3.19 - d.y);
	float panel = block(label, vec2(1.196, .459), aa);
	float num = number(label / .671, slot, aa / .671);
	float soil = block(d, vec2(6.68, 3.04), aa) * .18;
	return vec3(max(panel, soil), max(max(side, end), hatch), max(max(tab, jamb), num));
}

vec3 freight(vec2 p, bool cold, float aa) {
	// Bay centres, widths and order follow Frostline and Balsa loading doors.
	float span = cold ? 7.55 : 7.61;
	float x = cold ? 5.80 - p.x : p.x + 17.87;
	float bay = clamp(floor(x / span + .5), 0., cold ? 2. : 3.);
	float lane = (x - span * bay) * (cold ? 1. : -1.);
	float v = -p.y - (cold ? 12.44 : 12.15);
	float length_m = cold ? 6.27 : 8.37;
	float half_m = cold ? 2.50 : 2.55;
	float along = stroke(v - length_m * .5, length_m * .5, aa);
	float side = stroke(abs(lane) - half_m, .067, aa) * along;
	float turning = block(vec2(abs(lane) - half_m - .24, v - length_m), vec2(.31, .074), aa);
	float hatch = block(vec2(abs(lane) - 3.07, v - 1.81), vec2(.40, 1.8), aa)
			* dash(v - abs(lane) * .68, .69, .163, aa);
	float tire = stroke(abs(lane) - .98, .179, aa) * along * .22;
	float center = stroke(lane, .062, aa) * dash(v - .44, 1.28, .36, aa) * stroke(v - 1.61, 1.51, aa);
	float title = cold ? 4.31 : 5.10;
	float mark = number(vec2(lane, title - v) / 1.26, int(bay) + 1, aa / 1.26);
	float pad = block(vec2(lane, title - v), vec2(1.38, .961), aa);
	float end = block(vec2(lane, v - length_m + .55), vec2(.99, .083), aa);
	return vec3(max(tire, pad * .84), max(max(side, center), max(hatch, turning)), max(mark, end));
}

vec3 slip(vec2 p, float aa) {
	float x = abs(p.x);
	float v = -p.y - 12.1;
	float rail = min(abs(x - 4.52), abs(x - 7.03));
	float center = dash(v - 1.5, 3.45, .90, aa) * stroke(rail, .062, aa);
	float tire = stroke(x - 5.775, .42, aa) * .18;
	float walk = dash(v, 2.77, .70, aa) * stroke(x - 9.58, .055, aa);
	float cross = block(vec2(p.x, v - 6.7), vec2(9.27, .88), aa) * dash(x, .92, .222, aa);
	float safe = block(vec2(p.x, v - 8.05), vec2(9.41, .105), aa);
	return vec3(tire, max(center, safe), max(walk, cross));
}

void fragment() {
	vec2 p = UV;
	float aa = max(.005, .53 * max(length(dFdx(p)), length(dFdy(p))));
	int kind = int(round(UV2.x));
	vec3 marks = vec3(0.);
	if (kind == 0) marks = gantry(p, aa);
	else if (kind == 1) marks = stack_marks(p, int(round(UV2.y)), aa);
	else if (kind == 2 || kind == 3) marks = freight(p, kind == 3, aa);
	else marks = slip(p, aa);
	float opacity = max(marks.r, max(marks.g, marks.b));
	if (opacity < .014) discard;
	vec3 ink = mix(pitch, yellow, marks.g);
	ink = mix(ink, chalk, marks.b);
	float grain = 1. - smoothstep(.034, .16, aa);
	float wear = site_noise(p * .31 + UV2.y);
	float grit = grain * (site_noise(p * 12.21) - .5);
	ALBEDO = ink * (.89 + .114 * wear + .14 * grit);
	ROUGHNESS = .78 + .13 * wear;
	float fade = (1. - smoothstep(.27, 1.48, aa)) * (1. - smoothstep(318., 485., length(VERTEX)));
	ALPHA = clamp(opacity * (.81 + .223 * wear + .24 * grit) * fade, 0., 1.);
}

shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/site_noise.gdshaderinc"

global uniform float city_twilight;
uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D grass : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool beacons = false;

varying vec2 metres;
varying vec3 sight;
varying vec3 course_x;
varying vec3 course_z;

const float STRIP = 40.;
const float TAXI = -56.;

void vertex() {
	metres = VERTEX.xz;
	sight = (INV_VIEW_MATRIX[3].xyz - (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz);
	course_x = normalize(MODELVIEW_NORMAL_MATRIX[0]);
	course_z = normalize(MODELVIEW_NORMAL_MATRIX[2]);
}

// Integrate short paint strokes over a pixel, including oblique approaches.
float stripe(float d, float half_width, float aa) {
	return clamp((min(d + aa, half_width) - max(d - aa, -half_width)) / (2. * aa), 0., 1.);
}

float slab(vec2 p, vec2 extent, vec2 aa) {
	return stripe(p.x, extent.x, aa.x) * stripe(p.y, extent.y, aa.y);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 axis = b - a;
	return length(p - mix(a, b, clamp(dot(p - a, axis) / dot(axis, axis), 0., 1.)));
}

float loop_mark(vec2 p, vec2 half_size) {
	vec2 a = abs(p) - half_size;
	return abs(max(max(a.x, a.y), (a.x + a.y + .91) * .707107));
}

// Bespoke stencils, with the top of each pair towards midfield.
float designation(vec2 p, bool west, float aa) {
	float d;
	if (west) {
		d = loop_mark(p + vec2(3.12, 0.), vec2(1.82, 7.35));
		d = min(d, loop_mark(p - vec2(3.12, 3.81), vec2(1.82, 3.54)));
		d = min(d, segment(p, vec2(4.94, 1.8), vec2(4.94, -4.7)));
		d = min(d, segment(p, vec2(4.94, -4.7), vec2(2.94, -7.35)));
		d = min(d, segment(p, vec2(2.94, -7.35), vec2(1.55, -7.35)));
	} else {
		d = segment(p, vec2(-4.94, 7.35), vec2(-1.3, 7.35));
		d = min(d, segment(p, vec2(-1.3, 7.35), vec2(-1.3, 2.45)));
		d = min(d, segment(p, vec2(-1.3, 2.45), vec2(-4.94, -3.1)));
		d = min(d, segment(p, vec2(-4.94, -3.1), vec2(-4.94, -7.35)));
		d = min(d, segment(p, vec2(-4.94, -7.35), vec2(-1.3, -7.35)));
		d = min(d, segment(p, vec2(1.28, 7.35), vec2(5.15, 7.35)));
		d = min(d, segment(p, vec2(5.15, 7.35), vec2(1.48, -7.35)));
	}
	return stripe(d, .67, aa);
}

float repeat_distance(float d, float pitch) {
	return abs(mod(d + pitch * .5, pitch) - pitch * .5);
}

// Radius of the swept asphalt fillet at a right-angle intersection.
float join_edge(float a, float b, float radius) {
	vec2 q = min(vec2(a, b) - radius, vec2(0.));
	return radius - length(q);
}

vec3 wearing_course(vec2 p, vec2 aa, float near_detail, float grain, float turf) {
	float x = abs(p.x);
	float strip = abs(p.y - STRIP);
	float taxi = abs(p.y - TAXI);
	float turn = abs(abs(x - 384.) - 192.);
	float end = 610. - x;
	float blur = max(aa.x, aa.y);
	// The parallel taxiway, four links and the apron have flared junctions.
	float taxi_edge = max(taxi - 9., x - 585.);
	float link_edge = max(turn - 8., abs(p.y + 8.) - 48.);
	float turn_edge = min(taxi_edge, link_edge);
	if (p.y > TAXI && p.y < STRIP) {
		float fillet = min(join_edge(turn - 8., strip - 15., 14.),
				join_edge(turn - 8., taxi - 9., 12.));
		turn_edge = min(turn_edge, max(fillet, max(x - 585., -p.y + TAXI)));
	}
	float run_edge = max(strip - 15., x - 651.);
	float apron = max(x - 612., p.y + 74.);
	turn_edge = min(turn_edge, max(x - 507., p.y - TAXI));
	// Two reinforced pads at each end of the apron.
	float rotor = abs(abs(x - 576.) - 20.);
	turn_edge = min(turn_edge, max(rotor - 8., abs(p.y + 69.) - 13.));
	float edge = min(run_edge, min(turn_edge, apron));
	float pavement = 1. - smoothstep(2.1 - blur, 2.1 + blur, edge);
	float shoulder = smoothstep(-blur, blur, edge);
	float moisture = site_noise(p * .032);
	float binder = site_noise(p * .29);
	vec3 meadow = mix(vec3(.129, .18, .061), vec3(.30, .299, .127), moisture);
	meadow *= 1. + sin(p.y * .83 + .1 * moisture) * .045 + (turf - .36) * .55 * near_detail;
	meadow *= 1. - .24 * (1. - smoothstep(1., 4., abs(edge - 3.)));
	vec3 asphalt = mix(vec3(.065, .075, .081), vec3(.105, .114, .116),
			smoothstep(-blur, blur, run_edge));
	asphalt = mix(asphalt, vec3(.158, .157, .139), shoulder * .87);
	vec2 seam = abs(mod(p + vec2(3., 1.), 6.) - 3.);
	float joints = max(stripe(seam.x, .014, aa.x), stripe(seam.y, .014, aa.y));
	vec3 slab_colour = vec3(.385, .359, .301) * (1. - .46 * joints);
	slab_colour *= .94 + .12 * site_cell(floor((p + vec2(3., 1.)) / 6.));
	float slab_mask = 1. - smoothstep(-blur, blur, apron);
	asphalt = mix(asphalt, slab_colour, slab_mask);
	vec3 base = mix(meadow, asphalt * (.88 + .19 * binder + .08 * moisture), pavement);
	base *= clamp(1. + (grain - .302) * 4.2 * near_detail * pavement, .51, 1.65);

	// Segmented wind circles. A mown verge gives each pole a visible footing.
	float ring = length(vec2(x - 274., p.y - 89.));
	float white = stripe(ring - 7.8, .36, blur);
	float yellow = 0.;
	float red = 0.;
	if (strip < 19.) {
		float edge_line = stripe(strip - 14.63, .22, aa.y);
		edge_line *= smoothstep(-aa.x, aa.x, end);
		if (p.y < STRIP) {
			edge_line *= smoothstep(9. - aa.x, 9. + aa.x, turn);
		}
		white = max(white, edge_line);
		white = max(white, slab(vec2(end, strip), vec2(.52, 14.84), aa));
		float comb = stripe(repeat_distance(strip - 2.37, 3.08), .88, aa.y);
		white = max(white, comb * slab(vec2(end - 17., strip - 7.1), vec2(11., 6.1), aa));
		if (abs(end - 44.) < 13. && strip < 9.) {
			white = max(white, designation(vec2(-sign(p.x) * (p.y - STRIP), end - 44.), p.x < 0., blur));
		}
		white = max(white, slab(vec2(repeat_distance(x, 48.), strip), vec2(14., .246), aa)
				* (1. - smoothstep(542. - aa.x, 542. + aa.x, x)));
		white = max(white, slab(vec2(end - 250., strip - 8.82), vec2(18., 2.47), aa));
		float paired = min(abs(end - 147.), abs(end - 362.));
		white = max(white, slab(vec2(paired, abs(strip - 9.) - 1.13), vec2(9., .57), aa));
		float chevron = repeat_distance(end + strip * .8, 13.);
		yellow = max(yellow, stripe(chevron, .62, blur) *
				slab(vec2(end + 21., strip), vec2(17., 13.3), aa));
		// Darken two groups of tire traces near each touchdown point.
		float trace = smoothstep(114., 254., end) * (1. - smoothstep(290., 486., end));
		float rubber = 1. - smoothstep(.1, 2.3, abs(strip - 2.13));
		base *= 1. - .44 * trace * rubber * (.34 + .66 * site_noise(vec2(p.x * .06, p.y * 6.)));
	}
	if (p.y < STRIP && p.y > TAXI - 10.) {
		float centre = stripe(taxi, .117, aa.y) * (1. - smoothstep(555. - aa.x, 555. + aa.x, x));
		float side = step(STRIP - 22., p.y);
		float link = stripe(turn, .11, aa.x) * stripe(p.y + 8., 26., aa.y);
		float delta = abs(p.y - mix(TAXI, STRIP, side));
		if (delta < 22. && turn < 22. && (p.y > TAXI || side > .5)) {
			float radius = length(vec2(turn, delta) - 22.);
			float arc = stripe(radius - 22., .11, blur);
			if (x > 576. && (p.y < 0. || x > 595.)) {
				arc = 0.;
			}
			link = max(link, arc);
		}
		// Solid pair and broken pair face opposite sides of the hold point.
		float hold = stripe(abs(abs(p.y + 14.) - .55) - .268, .117, aa.y);
		if (p.y > -14.) {
			hold *= stripe(repeat_distance(p.x, 1.54), .40, aa.x);
		}
		hold *= stripe(turn, 7.54, aa.x);
		float lines = stripe(abs(turn - 7.25) - .215, .085, aa.x) * stripe(p.y + 10., 21.8, aa.y);
		float boundary = stripe(abs(taxi - 8.19) - .22, .085, aa.y) * stripe(x, 575., aa.x);
		boundary *= p.y < TAXI ? step(510., x) * step(9., rotor) : step(17., turn);
		yellow = max(yellow, max(hold, max(lines, max(boundary, max(centre, link)))));
	}
	if (p.y < TAXI && x < 615.) {
		float stand = repeat_distance(p.x, 48.);
		if (x < 506.) {
			yellow = max(yellow, slab(vec2(stand, p.y + 76.), vec2(.116, 20.), aa));
			yellow = max(yellow, slab(vec2(stand, p.y + 96.), vec2(2.0, .14), aa));
			white = max(white, slab(vec2(stand - 13., p.y + 92.), vec2(.107, 12.), aa));
			red = slab(vec2(stand - 18.5, p.y + 96.), vec2(.104, 8.), aa);
			red = max(red, slab(vec2(stand, p.y + 80.), vec2(13., .112), aa));
		} else {
			vec2 h = vec2(rotor, p.y + 90.);
			white = max(white, stripe(length(h) - 10.2, .38, blur));
			white = max(white, slab(h - vec2(2.1, 0.), vec2(.54, 3.8), aa));
			white = max(white, slab(h, vec2(2.1, .52), aa));
			yellow = max(yellow, slab(vec2(rotor, p.y + 67.), vec2(.11, 11.), aa));
		}
	}
	vec3 paint = mix(base, vec3(.78, .497, .076), yellow);
	paint = mix(paint, vec3(.59, .073, .037), red);
	paint = mix(paint, vec3(.82, .79, .686), white);
	return mix(base, paint, 1. - clamp(.3 - grain, 0., .18) * near_detail);
}

void fragment() {
	vec2 aa = max(fwidth(metres) * .5, vec2(.00045));
	float detail = 1. - smoothstep(.021, .16, max(aa.x, aa.y));
	if (beacons) {
		vec3 light = COLOR.rgb;
		if (COLOR.a < .5) {
			float angle = atan(sight.y, length(sight.xz));
			light = mix(vec3(1., .11, .049), vec3(1., .959, .819),
					smoothstep(-.001, .001, angle - radians(COLOR.a * 10.)));
		}
		light = OUTPUT_IS_SRGB ? light : pow(light, vec3(2.2));
		ALBEDO = light;
		ROUGHNESS = .29;
		EMISSION = light * mix(.67, 3.45, city_twilight);
	} else {
		float grain = texture(aggregate, metres * .5).g;
		float turf = texture(grass, metres * .21).g;
		vec2 slope = texture(relief, metres * .5).rg * 2. - 1.;
		vec3 tint = wearing_course(metres, aa, detail, grain, turf);
		ALBEDO = OUTPUT_IS_SRGB ? pow(tint, vec3(1. / 2.2)) : tint;
		ROUGHNESS = clamp(.90 - (grain - .302) * detail, .62, .96);
		NORMAL = normalize(NORMAL + (slope.x * course_x + slope.y * course_z) * detail * .62);
	}
}

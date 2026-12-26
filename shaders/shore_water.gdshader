shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/site_noise.gdshaderinc"
#include "res://shaders/shore_color.gdshaderinc"

uniform sampler2D shore_distance : repeat_disable, filter_linear;
uniform vec4 shore_region;
uniform float shore_metres;
varying vec3 sea_position;

void vertex() {
	sea_position = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	// Recover the plane intersection per pixel. The horizon can be over
	// thirty kilometres from a jetty, on the very same triangle.
	vec3 dir = mat3(INV_VIEW_MATRIX) * -VIEW;
	vec2 p = sea_position.xz;
	float distance_to_eye = length(VERTEX);
	if (abs(dir.y) > .0001) {
		distance_to_eye = (sea_position.y - CAMERA_POSITION_WORLD.y) / dir.y;
		p = CAMERA_POSITION_WORLD.xz + distance_to_eye * dir.xz;
	}
	float footprint = length(fwidth(p));
	float t = TIME;
	float broad = 1. - smoothstep(5., 43., footprint);
	float detail = (1. - smoothstep(.08, 1.4, footprint)) * (1. - smoothstep(190., 750., distance_to_eye));
	float d = texture(shore_distance, (p - shore_region.xy) / shore_region.zw).r * shore_metres;
	float shelf = 1. - smoothstep(11., shore_metres, d);
	// Submerged sand bars are stationary. Small variations travel across
	// them with the longer swell. Avoid high-frequency noise towards the sun.
	float bed = .5;
	float breeze = .5;
	float foam = 0.;
	vec2 slope = vec2(0.);
	if (broad > 0.) {
		bed = mix(.5, site_noise(p * .021), broad);
		breeze = mix(.5, site_noise(p * .045 + vec2(.032, -.012) * t), broad);
		vec2 waves = vec2(dot(p, vec2(.206, .434)), dot(p, vec2(.583, -.24)));
		waves += vec2(t * .93, -t * .76) + 7.5 * vec2(bed, breeze) + 2.8 * vec2(breeze, bed);
		vec2 roll = cos(waves);
		float amplitude = broad * (1. - smoothstep(.91, 4.1, footprint));
		slope = (vec2(.01, .021) * roll.x + vec2(.021, -.009) * roll.y) * amplitude;
	}
	vec3 deep = mix(vec3(.006, .054, .115), vec3(.022, .144, .216), bed * .68 + breeze * .32);
	vec3 shoal = mix(vec3(.013, .147, .203), vec3(.071, .335, .328), .62 * bed + .38 * breeze);
	vec3 colour = mix(deep, shoal, shelf * (.76 + .24 * bed));
	if (detail > 0.) {
		vec2 warp = vec2(site_noise(p * .27 + t * .14), site_noise(p * .39 - t * .11));
		vec2 q = p + .53 * warp;
		vec2 chop = vec2(dot(q, vec2(1.07, 3.06)), dot(q, vec2(3.92, -.92)));
		chop += vec2(t * 1.68, t * -2.13) + 3.3 * warp;
		vec2 crest = sin(chop);
		float band = 1. - smoothstep(.21, 1.07, footprint);
		slope += vec2(.042 * crest.y + .014 * crest.x, .049 * crest.x - .009 * crest.y) * band;
		colour *= 1. + .031 * (crest.x + crest.y) * band;
		if (footprint < .48) {
			vec2 cells = vec2(dot(q, vec2(1.94, .68)), dot(q, vec2(.47, 3.04)));
			cells += .23 * crest + vec2(-.34, .18) * t;
			vec2 grain = vec2(site_noise(cells), site_noise(mat2(vec2(.8, -.6), vec2(.6, .8)) * cells));
			slope += (grain - .5) * .19 * detail * (1. - smoothstep(.075, .48, footprint));
			if (footprint < .21) {
				slope += .075 * (vec2(site_noise(cells * 2.95 + t * .27), site_noise(cells * 3.56 - t * .42)) - .5)
						* detail * (1. - smoothstep(.035, .21, footprint));
			}
			// Sparse patches of white water break up the contact line.
			float breaker = sin(d * 2.28 + t * 1.53 + 4.6 * warp.x + 8.3 * bed);
			foam = (1. - smoothstep(11., 23., d)) * smoothstep(.63, 1., breaker)
					* smoothstep(.56, .94, .64 * grain.x + .36 * warp.y) * detail;
		}
	}
	ALBEDO = shore_albedo(mix(colour, vec3(.63, .797, .812), foam * .52));
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(slope.x, 0., slope.y));
	ROUGHNESS = mix(.34, .251, detail) + foam * .4;
	SPECULAR = .49;
}

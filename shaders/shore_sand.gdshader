shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_color.gdshaderinc"
#include "res://shaders/shore_color.gdshaderinc"

uniform vec4 tint : source_color;
uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 shore;
varying float height;

void vertex() {
	vec3 axis = abs(NORMAL.x) > .93 ? vec3(0., 0., 1.) : vec3(1., 0., 0.);
	TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
	shore = VERTEX.xz;
	// Flat pads keep their sand colour at every elevation.
	height = NORMAL.y >= .99995 ? .135 : VERTEX.y;
	if (abs(NORMAL.y) < .1) {
		shore = vec2(dot(VERTEX, TANGENT), dot(VERTEX, BINORMAL));
	}
}

void fragment() {
	vec2 dx = dFdx(shore);
	vec2 dy = dFdy(shore);
	float footprint = length(abs(dx) + abs(dy));
	float drift = site_noise(shore * .082);
	float bed = site_noise(shore * .43 + drift * 2.8);
	float tone = .96 + .20 * (drift - .5) + .09 * (bed - .5);
	vec2 slope = vec2(0.);
	float close = 1. - smoothstep(.024, .20, footprint);
	if (close > 0.) {
		// Blend two sizes of the same fine sand scan. Its grain is centred
		// about 0.455. Sand carries none of the gravel path's aggregate.
		vec2 uv = shore * .61;
		mat2 turn = mat2(vec2(.6, .8), vec2(-.8, .6));
		vec3 texel = textureGrad(albedo_map, uv, dx * .61, dy * .61).rgb;
		float grain = dot(texel, vec3(.299, .587, .114));
		float dust = textureGrad(albedo_map, turn * shore * 1.74, turn * dx * 1.74, turn * dy * 1.74).g;
		tone += ((grain - .455) * 1.05 + (dust - .447) * .46) * close;
		slope = (textureGrad(normal_map, uv, dx * .61, dy * .61).rg * 2. - 1.) * .62;
		// Wind ripples are strongest in loose patches. Filter out their
		// crests before a single pixel covers more than half a wavelength.
		vec2 wind = vec2(.936, -.352);
		float phase = dot(shore, wind) * 19.8 + bed * 7. + drift * 18. + site_noise(shore * 2.35) * 2.1;
		float strength = smoothstep(.34, .71, bed) * (1. - smoothstep(.05, .14, footprint));
		slope += wind * (.038 * cos(phase) + .011 * cos(phase * 2.)) * strength;
		tone += .017 * sin(phase) * strength;
	}
	vec3 colour = vec3(tone) + vec3(.035, .008, -.055) * (drift - .5);
	ALBEDO = tint.rgb * (OUTPUT_IS_SRGB ? pow(max(colour, vec3(.05)), vec3(1. / 2.2)) : colour);
	NORMAL = normalize(NORMAL + (slope.x * TANGENT + slope.y * BINORMAL) * close);
	// The last 17 cm of the beach fall to the island's ground plane.
	// Follow the same broad patches of soil and grass as the adjoining bank.
	float transition = smoothstep(-.03, .112, height + (bed - .5) * .082);
	// Level the two ends of the bank against the actual horizontal normals.
	vec3 up = mat3(VIEW_MATRIX) * vec3(0., 1., 0.);
	float blend = min(1., 4. * transition * (1. - transition));
	NORMAL = normalize(mix(up, NORMAL, max(blend, transition)));
	vec3 bank = terrain_color(shore, height, 0., CAMERA_POSITION_WORLD.y, true);
	bank = dune_colour(bank, shore, height);
	ALBEDO = mix(shore_albedo(bank), ALBEDO, transition);
	ROUGHNESS = mix(.97, .91 + .055 * bed, transition);
	SPECULAR = mix(.5, .16, transition);
}

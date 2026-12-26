shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/terrain_color.gdshaderinc"
#include "res://shaders/shore_color.gdshaderinc"

uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float width = length(abs(dx) + abs(dy));
	float dune = site_noise(p * .081);
	float wash = site_noise(p * .53 + dune * 2.5);
	float land = 1. - smoothstep(0., .77, UV.x * (.59 + .54 * dune + .73 * wash));
	vec3 soil = terrain_color(p, world.y, 0., CAMERA_POSITION_WORLD.y, true);
	soil = dune_colour(soil, p, world.y);
	vec3 quartz = mix(vec3(.48, .355, .19), vec3(.686, .56, .337), dune);
	float close = 1. - smoothstep(.042, .25, width);
	vec2 bump = vec2(0.);
	if (close > 0.) {
		vec3 texel = textureGrad(albedo_map, p * .61, dx * .61, dy * .61).rgb;
		quartz *= 1. + (dot(texel, vec3(.299, .587, .114)) - .455) * close;
		bump = (textureGrad(normal_map, p * .61, dx * .61, dy * .61).xy * 2. - 1.) * close;
	}
	// The sea plane stays fixed for vessels. Moving patches of spent foam
	// run up the slope and leave a band of darker, reflective sand behind.
	float ripple = sin(TIME * 1.37 + dot(p, vec2(.15, .068)) + dune * 4.);
	float depth = -world.y + .048 * ripple + .075 * (wash - .5);
	float wet = smoothstep(.688, .966, depth + .034 * dune);
	float front = smoothstep(.971, 1.047, depth);
	float air = site_noise(p * 2.95 + .36 * ripple);
	float foam = front * smoothstep(.30, .92, .48 * wash + .52 * air + depth - .98);
	vec3 sand = mix(quartz * (1. - .46 * wet), vec3(.604, .773, .752), foam);
	ALBEDO = shore_albedo(mix(sand, soil, land));
	ROUGHNESS = mix(.91 - wet * .66 + foam * .48, .97, land);
	vec3 up = mat3(VIEW_MATRIX) * vec3(0., 1., 0.);
	vec3 grain = mat3(VIEW_MATRIX) * vec3(bump.x, 0., bump.y);
	NORMAL = normalize(mix(NORMAL + grain * (.59 - .43 * wet), up, land));
}

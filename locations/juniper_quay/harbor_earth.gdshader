shader_type spatial;

varying vec3 world_position;
varying vec3 world_normal;

#include "res://shaders/site_noise.gdshaderinc"

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = world_position.xz;
	float variation = site_noise(p * .032) * .63 + site_noise(p * .12) * .26 + site_noise(p * .63) * .11;
	float green = smoothstep(.40, .79, variation) * smoothstep(.54, .96, world_normal.y);
	vec3 sand = mix(vec3(.285, .215, .134), vec3(.43, .339, .216), variation);
	vec3 rock = mix(vec3(.245, .222, .181), vec3(.36, .318, .259), variation);
	vec3 stone = mix(rock, sand, smoothstep(.49, .91, world_normal.y));
	ALBEDO = mix(stone, vec3(.168, .225, .099), green * .81);
	ROUGHNESS = .91;
	SPECULAR = .24;
}

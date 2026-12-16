shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;
varying float basin_z;
uniform bool shore_water = false;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	basin_z = shore_water ? -152.0 : VERTEX.z;
}

void fragment() {
	vec2 p = world_position.xz;
	float t = TIME * 0.8;
	float drift = sin(dot(p, vec2(.15, .12))) * 1.9;
	float a = dot(p, vec2(0.38, 0.72)) + t + drift;
	float b = dot(p, vec2(-0.74, 0.22)) - t * 1.4 + drift;
	float c = dot(p, vec2(1.47, 0.96)) + t * 1.2;
	float crest = sin(a) * 0.22 + sin(b) * 0.18 + sin(c) * 0.10 + 0.5;
	float shoal = 1.0 - smoothstep(2.0, 36.0, basin_z + 152.0);
	float distance_fade = 1.0 - smoothstep(38.0, 230.0, length(VERTEX));
	ALBEDO = mix(vec3(0.028, 0.15, 0.205), vec3(0.07, 0.24, 0.245), shoal);
	ALBEDO *= 0.94 + crest * 0.11;
	NORMAL_MAP = vec3(vec2(cos(a) * 0.075 + cos(c) * 0.025,
			cos(b) * 0.065 + cos(c) * 0.03) + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.42 * distance_fade;
	ROUGHNESS = 0.38 + 0.08 * crest;
	SPECULAR = 0.55;
}

shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;

varying flat float blade_tone;

void vertex() {
	vec2 base = MODEL_MATRIX[3].xz;
	float gust = 0.62 * sin(dot(base, vec2(0.84, 0.63)) + TIME * 1.22)
			+ 0.38 * sin(dot(base, vec2(-0.49, 1.3)) + TIME * 2.04);
	float flex = UV2.y * UV2.y;
	VERTEX.xz += flex * vec2(0.017 * gust, 0.009 * (gust + 0.16));
	blade_tone = INSTANCE_CUSTOM.r;
}

vec3 linear_colour(vec3 srgb) {
	return mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), srgb));
}

void fragment() {
	vec3 srgb = vec3(UV, UV2.x) * mix(0.88, 1.10, blade_tone);
	ALBEDO = OUTPUT_IS_SRGB ? srgb : linear_colour(srgb);
	vec3 up = normalize(VIEW_MATRIX[1].xyz);
	vec3 leaf = dot(NORMAL, up) > 0.0 ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(leaf, up, 0.56));
	ROUGHNESS = 0.78;
	SPECULAR = 0.19;
	AO = mix(0.83, 1.0, smoothstep(0.0, 0.44, UV2.y));
	AO_LIGHT_AFFECT = 0.24;
	BACKLIGHT = ALBEDO * 0.11;
}

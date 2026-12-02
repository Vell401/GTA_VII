shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D aggregate_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform bool vertex_tint = false;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float aggregate = texture(aggregate_map, world_xz * 1.12).r;
	float mottling = texture(aggregate_map, world_xz * 0.20 + vec2(0.63, 0.28)).r;
	if (OUTPUT_IS_SRGB) {
		aggregate = pow(aggregate, 2.2);
		mottling = pow(mottling, 2.2);
	}
	float nearby = 1.0 - smoothstep(30.0, 155.0, length(VERTEX));
	float chip = (1.0 - smoothstep(0.053, 0.091, aggregate)) * smoothstep(0.085, 0.25, mottling);
	vec3 paint = tint;
	if (vertex_tint) {
		vec3 vertex_color = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
		paint *= OUTPUT_IS_SRGB ? vertex_color : pow(vertex_color, vec3(2.2));
	}
	float weathering = chip * nearby * 0.63 + (1.0 - smoothstep(0.11, 0.26, mottling)) * 0.13;
	vec3 bare_asphalt = OUTPUT_IS_SRGB ? vec3(0.30, 0.29, 0.27) : vec3(0.071, 0.068, 0.061);
	ALBEDO = mix(paint, bare_asphalt, weathering);
	ROUGHNESS = 0.84 + weathering * 0.1;
	SPECULAR = 0.18;
}

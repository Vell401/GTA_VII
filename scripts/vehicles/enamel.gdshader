shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Both the cell streamer and moving traffic draw the same vehicle meshes.
uniform vec4 parked_paint : source_color;
varying vec3 enamel;

void vertex() {
	enamel = parked_paint.rgb;
	if (INSTANCE_CUSTOM.a > 0.60 && INSTANCE_CUSTOM.a < 0.80) {
		enamel = INSTANCE_CUSTOM.rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		enamel = mix(enamel * 12.92, 1.055 * pow(enamel, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.00313), enamel));
#endif
	}
}

void fragment() {
	ALBEDO = enamel * COLOR.rgb;
	METALLIC = 0.38;
	ROUGHNESS = 0.30;
	CLEARCOAT = 0.84;
	CLEARCOAT_ROUGHNESS = 0.20;
}

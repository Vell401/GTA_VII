shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D livery : source_color, hint_default_white, filter_linear_mipmap;
uniform float metal_fraction = 0.14;
varying vec3 tint;
varying float stop_lamp;

void vertex() {
	tint = COLOR.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	tint = mix(tint / 12.92, pow((tint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), tint));
#endif
	stop_lamp = (1.0 - COLOR.a) * (1.0 - step(0.025, abs(INSTANCE_CUSTOM.a - 0.75)));
}

void fragment() {
	ALBEDO = tint * texture(livery, UV).rgb;
	METALLIC = metal_fraction;
	ROUGHNESS = 0.46;
	EMISSION = vec3(1.0, 0.052, 0.018) * stop_lamp * 1.7;
}

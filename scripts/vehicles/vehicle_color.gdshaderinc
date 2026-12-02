// The imported vertex palette and all moving-instance colours are linear.
vec3 vehicle_enamel(vec3 linear_rgb) {
	float strongest = max(max(linear_rgb.r, linear_rgb.g), max(linear_rgb.b, 0.001));
	float weakest = min(min(linear_rgb.r, linear_rgb.g), linear_rgb.b);
	float saturation = clamp((strongest - weakest) / strongest, 0.0, 1.0);
	vec3 absorption = pow(max(linear_rgb / strongest, vec3(0.001)), vec3(0.13));
	return linear_rgb * mix(0.78, 0.58, saturation) * mix(vec3(1.0), absorption, saturation);
}

vec3 vehicle_output(vec3 linear_rgb) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(linear_rgb * 12.92, 1.055 * pow(linear_rgb, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), linear_rgb));
#else
	return linear_rgb;
#endif
}

vec3 vehicle_paint_output(vec3 linear_rgb) {
	vec3 enamel = vehicle_enamel(linear_rgb);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility lights the metal in display space. Under the same sky
	// fully gamma-encoded metallic albedo washes a saturated blue into cyan.
	return mix(enamel, vehicle_output(enamel), 0.44);
#else
	return enamel;
#endif
}

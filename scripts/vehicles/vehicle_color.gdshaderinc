// Shared by the full body and the single-surface distance mesh.
const float ENAMEL_METAL = 0.44;
const float ENAMEL_ROUGHNESS = 0.225;
const float ENAMEL_COAT = 0.86;
const float ENAMEL_COAT_ROUGHNESS = 0.155;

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
	return mix(enamel, vehicle_output(enamel), 0.54);
#else
	return enamel;
#endif
}

// One flat value per triangle. The same palette slots are used on the
// player's car, traffic, rolling wheels and the Ocean Line running gear.
vec3 vehicle_finish(int slot, vec2 baked) {
	if (slot == 0) {
		return vec3(ENAMEL_METAL, ENAMEL_ROUGHNESS, 0.5);
	}
	if (slot == 2) { // Vulcanised tyres and seals
		return vec3(0.0, baked.y, 0.30);
	}
	if (slot == 3) { // Machined alloy
		return vec3(0.90, 0.29, 0.5);
	}
	if (slot == 4) { // Plated edges and wheel lips
		return vec3(0.97, 0.17, 0.5);
	}
	if (slot == 17) { // Opaque glass on the distance mesh
		return vec3(0.43, 0.18, 0.72);
	}
	return vec3(baked.x, clamp(baked.y, 0.07, 1.0), 0.5);
}

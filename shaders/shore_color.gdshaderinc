// Linear pigments in Forward+ and sRGB pigments in Compatibility.
vec3 shore_albedo(vec3 linear_colour) {
	if (OUTPUT_IS_SRGB) {
		vec3 c = max(linear_colour, vec3(0.0));
		return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(.0031308), c));
	}
	return linear_colour;
}

// Use one wind-blown mix on the plateau, the ramp to the beach and the
// upper edge of the tidal mesh. Raised headlands keep the original rock.
vec3 dune_colour(vec3 soil, vec2 p, float land_height) {
	float wind = site_noise(p * .43 + site_noise(p * .082) * 2.8);
	float low = 1. - smoothstep(.14, .57, land_height);
	return mix(soil, vec3(.43, .315, .167), (.28 + .51 * wind) * low);
}

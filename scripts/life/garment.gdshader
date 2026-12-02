shader_type spatial;
render_mode diffuse_burley;

// Pattern coordinates follow the cut of each garment, including scaled bodies.
varying vec3 cloth;
varying vec3 dye;
varying vec3 garment;

void vertex() {
	cloth = VERTEX;
	garment = INSTANCE_CUSTOM.rgb;
	dye = COLOR.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	dye = mix(dye / 12.92, pow((dye + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), dye));
#endif
}

float band(float distance_to_line, float width, float feather) {
	return 1.0 - smoothstep(width, width + feather, abs(distance_to_line));
}

void fragment() {
	vec3 base = dye;
	float edge = max(fwidth(cloth.x), fwidth(cloth.y)) + 0.002;
	float x = cloth.x;
	float y = cloth.y;
	float front = 1.0 - smoothstep(-0.15, 0.0, cloth.z);
	float fold = 0.045 * sin(23.0*x + 1.5*sin(6.0*y)) * (1.0-smoothstep(-0.32, 0.1, y));
	if (garment.r < 0.75) {
		// Ribbed neckline and stitched chest pocket on a cotton shirt.
		float collar = band(y - 0.44 + 0.09 * front * (1.0 - smoothstep(0.0, 0.19, abs(x))), 0.02, edge);
		float pocket = max(band(abs(x - 0.20) - 0.085, 0.008, edge) * step(abs(y - 0.055), 0.073),
			band(abs(y - 0.055) - 0.073, 0.008, edge) * step(abs(x - 0.20), 0.085));
		base *= 1.0 - 0.34*collar - 0.21*pocket*front;
	} else if (garment.r < 1.5) {
		float stripes = band(fract((y + 0.15) * 7.0) - 0.5, 0.12, edge*7.0);
		stripes *= (1.0 - smoothstep(0.22, 0.26, y)) * smoothstep(-0.37, -0.32, y);
		base = mix(base, vec3(0.72, 0.69, 0.61), stripes*0.52);
	} else if (garment.r < 2.5) {
		// Open jacket above the zip exposes an undershirt.
		float opening = max(0.009, (y + 0.12)*0.36);
		float tee = 1.0 - smoothstep(opening-edge, opening+edge, abs(x));
		base = mix(base, vec3(0.62, 0.64, 0.60), tee*front);
		base *= 1.0 - band(abs(x) - opening - 0.014, 0.011, edge)*front*0.42;
	} else if (garment.r < 3.5) {
		float tape = max(band(y + 0.14, 0.034, edge), band(abs(x)-0.25, 0.030, edge) * step(-0.14, y));
		base = mix(base, vec3(0.69, 0.71, 0.63), tape*0.89);
	} else {
		// Separate bag instances carry a pocket flap.
		base *= 1.0 - 0.28 * band(y - 0.03, 0.027, edge);
	}
	if (garment.g > 0.5 && garment.r < 3.5) {
		float strap_x = garment.g > 1.5 ? x - (0.32 - (y+0.45)*0.62) : abs(x) - 0.30;
		base = mix(base, vec3(0.077, 0.073, 0.062), band(strap_x, 0.040, edge)*front);
	}
	ALBEDO = base * (1.0 + fold);
	ROUGHNESS = 0.87;
}

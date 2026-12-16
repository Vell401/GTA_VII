shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying flat vec3 plant_sample;

vec3 to_output(vec3 srgb, bool srgb_output) {
	return srgb_output ? srgb : mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), srgb));
}

void vertex() {
	plant_sample = INSTANCE_CUSTOM.rgb;
	float camera_distance = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	float detail = 1.0 - smoothstep(11.0, 22.0, camera_distance);
	VERTEX.y = mix(-0.006, VERTEX.y, detail);
}

void fragment() {
	float part = floor(UV2.x);
	float shade = fract(UV2.x) * 1.25;
	float straw = step(1.0, UV2.y);
	float hue = UV2.y - 2.0 * straw;
	vec3 colour;
	float softness = 0.30;
	float cavity = 0.84 + 0.16 * shade;
	float roughness = 0.82;
	float mixture = clamp(hue + (plant_sample.r - 0.5) * 0.44, 0.0, 1.0);
	if (part < 0.5) {
		float t = UV.y;
		float lateral = abs(2.0 * UV.x - 1.0);
		float pixel = max(fwidth(t), fwidth(lateral));
		float fine = 1.0 - smoothstep(0.13, 0.55, pixel);
		float chevron = t - (0.48 + 0.25 * lateral);
		float marking = 1.0 - smoothstep(0.025, 0.106 + 0.15 * pixel, abs(chevron));
		marking *= (0.16 + 0.78 * plant_sample.g * plant_sample.g) * (1.0 - smoothstep(0.68, 1.09, lateral));
		float rib = (1.0 - smoothstep(0.008, 0.17, lateral)) * sin(3.141593 * t);
		float secondary_veins = 0.5 + 0.5 * cos((t - 0.23 * lateral) * 37.7);
		secondary_veins *= fine * smoothstep(0.13, 0.33, t) * (1.0 - smoothstep(0.75, 1.0, t));
		colour = mix(vec3(0.254, 0.362, 0.281), vec3(0.432, 0.542, 0.422), mixture);
		vec3 dusty = mix(vec3(0.307, 0.377, 0.279), vec3(0.432, 0.475, 0.359), mixture);
		colour = mix(colour, dusty, 0.55 * smoothstep(0.49, 0.91, plant_sample.b));
		colour *= mix(0.72, 1.02, shade) + (0.07 * rib + 0.042 * secondary_veins);
		colour = mix(colour, vec3(0.532, 0.598, 0.481), marking * (0.40 + 0.37 * fine));
		roughness = 0.75;
	} else if (part < 1.5) {
		colour = mix(vec3(0.192, 0.285, 0.194), vec3(0.377, 0.444, 0.290), shade);
	} else if (part < 2.5) {
		vec3 green = mix(vec3(0.273, 0.361, 0.243), vec3(0.412, 0.485, 0.316), mixture);
		colour = mix(green, vec3(0.459, 0.423, 0.276), straw * plant_sample.g * 0.56);
		colour *= mix(0.71, 1.13, shade);
	} else {
		vec3 floret = mix(vec3(0.778, 0.769, 0.652), vec3(0.905, 0.878, 0.776), mixture);
		vec3 foot = mix(vec3(0.458, 0.465, 0.306), vec3(0.62, 0.55, 0.40), plant_sample.b);
		colour = mix(foot, floret, shade);
		softness = 0.20;
		roughness = 0.88;
	}
	ALBEDO = to_output(colour, OUTPUT_IS_SRGB);
	BACKLIGHT = ALBEDO * vec3(0.35, 0.41, 0.27) * softness;
	AO = cavity;
	AO_LIGHT_AFFECT = 0.23;
	ROUGHNESS = roughness;
	SPECULAR = 0.13;
}

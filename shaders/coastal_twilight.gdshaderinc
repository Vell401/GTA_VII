// Linear equivalents of the blue-hour marine fog (#5b6981) and sky-lit foam.
const vec3 TWILIGHT_MARINE_HAZE = vec3(0.10462, 0.14126, 0.21953);
const vec3 TWILIGHT_FOAM = vec3(0.156, 0.208, 0.228);

vec3 coastal_output(vec3 linear_color) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(linear_color * 12.92, 1.055 * pow(linear_color, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), linear_color));
#else
	return linear_color;
#endif
}

vec3 twilight_sky(vec3 direction, vec3 sun, float cloud, float luminance) {
	float altitude = max(direction.y, 0.0);
	float height = pow(smoothstep(-0.02, 0.80, altitude), 0.52);
	float sunward = max(dot(direction, normalize(vec3(sun.x, 0.0, sun.z))), 0.0);
	float afterglow = pow(sunward, 4.0) * (1.0 - smoothstep(0.015, 0.44, altitude));
	vec3 air = mix(vec3(0.079, 0.130, 0.249), vec3(0.008, 0.022, 0.070), height);
	air += vec3(0.218, 0.078, 0.037) * afterglow;
	vec3 cloud_color = mix(vec3(0.024, 0.036, 0.075), vec3(0.100, 0.126, 0.192), luminance);
	cloud_color += vec3(0.118, 0.048, 0.036) * afterglow;
	vec3 sky = mix(air, cloud_color, cloud * 0.73);
	// A shallow marine layer hides the cloud bases and the last open water.
	return mix(TWILIGHT_MARINE_HAZE, sky, smoothstep(0.0, 0.13, altitude));
}

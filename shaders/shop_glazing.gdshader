shader_type spatial;
render_mode cull_disabled;

global uniform float city_twilight;
uniform vec4 plate : source_color;
uniform float finish;

// Interpolate the unnormalised reflected ray. Its intersection with a
// facing arcade then slides continuously across successive shop panes.
varying vec2 pane;
varying vec3 ray;

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 across = vec3(-n.z, 0.0, n.x);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 reflected = reflect(p - CAMERA_POSITION_WORLD, n);
	pane = vec2(dot(p, across), p.y - MODEL_MATRIX[3].y);
	ray = vec3(dot(reflected, across), reflected.y, abs(dot(reflected, n)));
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float incidence = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = 1.0 - incidence;
	rim = rim * rim * rim;
	// Native sky radiance and punctual lights provide the moving glints.
	// Keep the diffuse component low, particularly on the sunlit frontage.
	ALBEDO = plate.rgb * (OUTPUT_IS_SRGB ? 0.35 : 0.16);
	METALLIC = 0.28;
	SPECULAR = 0.74;
	ROUGHNESS = finish;
	ALPHA = mix(plate.a * 0.82 + 0.045, 0.54, rim);

	// A low-contrast proxy for the opposite frontage, without reading the
	// screen or rendering a reflection camera. Filter before repeating.
	vec2 hit = pane + 14.0 * ray.xy / max(ray.z, 0.12);
	vec2 bay = hit / vec2(3.55, 3.9);
	vec2 footprint = fwidth(bay);
	float detail = (1.0 - smoothstep(0.06, 0.34, max(footprint.x, footprint.y)))
			* smoothstep(0.06, 0.28, incidence);
	vec2 cell = floor(bay);
	float lamp = fract(dot(cell, vec2(0.38197, 0.714)));
	vec2 local = fract(bay) - 0.5;
	vec2 edge = abs(local);
	vec2 opening = 1.0 - smoothstep(vec2(0.33, 0.24), vec2(0.41, 0.38), edge);
	float sill = 1.0 - smoothstep(0.012, 0.055, abs(edge.y - 0.40));
	float wall = smoothstep(0.0, 0.7, hit.y) * (1.0 - smoothstep(8.8, 10.1, hit.y));
	// Light pools at the head of the panes and falls off toward the sill.
	float mullion = smoothstep(0.0, 0.046 + footprint.x, edge.x);
	float window = opening.x * opening.y * mix(0.42, 1.0, mullion);
	float fixture = 1.0 - smoothstep(0.008, 0.058 + footprint.y, abs(local.y - 0.21));
	float glow = 0.17 + 0.52 * smoothstep(-0.3, 0.25, local.y) + 0.6 * fixture;
	vec3 sun = vec3(0.276, 0.344, 0.42) * (0.82 - 0.62 * window + 0.40 * sill);
	vec3 dusk = vec3(0.54, 0.263, 0.096) * window * glow * smoothstep(0.45, 0.75, lamp);
	vec3 image = mix(sun, dusk, city_twilight) * wall * detail * (1.0 - smoothstep(30.0, 58.0, ray.z));
	EMISSION = OUTPUT_IS_SRGB ? sqrt(image) * 0.71 : image;
}

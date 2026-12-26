shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

global uniform float city_twilight;

varying vec3 lamp;
varying float strength;

void vertex() {
	// All lenses share one draw call. Reconstruct the centre of each patch
	// before projecting it, so there is no widening of the post or lens.
	vec3 centre = VERTEX - vec3(UV.x, 0., UV.y) * .025;
	vec3 eye = (MODELVIEW_MATRIX * vec4(centre, 1.)).xyz;
	vec3 sight = -eye / max(length(eye), .001);
	vec3 axis = normalize(MODELVIEW_MATRIX[0].xyz);
	float facing = dot(sight, axis) * UV2.x;
	float distance_m = length(eye);
	lamp = COLOR.rgb;
	if (UV2.y > 2.5) {
		// The PAPI transitions from red to white on the same angle as the
		// physical unit. The shrouds suppress the beam from behind.
		float angle = asin(clamp(dot(sight, normalize(MODELVIEW_MATRIX[1].xyz)), -1., 1.));
		lamp = mix(vec3(1., .11, .049), vec3(1., .959, .819),
				smoothstep(-.001, .001, angle - radians(COLOR.a * 10.)));
	} else if (UV2.y > .5) {
		vec3 reverse = UV2.y > 1.5 ? vec3(1., .68, .19) : vec3(1., .152, .061);
		lamp = mix(reverse, lamp, smoothstep(-.055, .055, facing));
	}
	float twilight = smoothstep(.015, .52, city_twilight);
	float fade = 1. - smoothstep(1250., 2700., distance_m);
	strength = twilight * fade * smoothstep(21., 78., distance_m);
	if (UV2.y > 2.5) {
		strength *= smoothstep(.72, .96, facing);
	}
	float radius_px = mix(5.3, 3.5, smoothstep(260., 1450., distance_m));
	// Depth test against intervening structures, but lead the tiny glass
	// dome by its own radius to prevent a dark hole through the centre.
	vec4 clip = PROJECTION_MATRIX * vec4(eye + sight * .146, 1.);
	clip.xy += UV * radius_px * 2. * clip.w / VIEWPORT_SIZE;
	POSITION = clip;
}

void fragment() {
	float r2 = dot(UV, UV);
	float glare = (.89 * exp(-23. * r2) + .11 * exp(-4.3 * r2)) * (1. - smoothstep(.75, 1., r2));
	ALBEDO = OUTPUT_IS_SRGB ? lamp * 1.28 : pow(lamp, vec3(2.2)) * 2.56;
	ALPHA = glare * strength;
}

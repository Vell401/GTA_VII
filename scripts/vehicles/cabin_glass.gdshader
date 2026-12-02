shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Cabin and seat locations are in model metres. Recessed forms show parallax
// through the tinted glass without transparency sorting between MultiMesh cars.
uniform float seat_height = 1.15;
uniform float seat_z = 0.0;
uniform float half_track = 0.43;
varying vec3 local_pos;
varying vec3 eye_delta;
varying float occupied;

void vertex() {
	local_pos = VERTEX;
	eye_delta = VERTEX - (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	occupied = step(0.60, INSTANCE_CUSTOM.a) * (1.0 - step(0.80, INSTANCE_CUSTOM.a));
}

float seat_form(vec3 ray, vec3 origin, vec3 center, vec3 radii) {
	vec3 v = normalize(ray / radii);
	vec3 p = (origin - center) / radii;
	float travel = -dot(p, v);
	float miss = length(p + v * travel);
	return (1.0 - smoothstep(0.85, 1.0, miss)) * step(0.0, travel);
}

void fragment() {
	vec3 ray = normalize(eye_delta);
	vec3 interior = vec3(0.026, 0.043, 0.048);
	if (dot(eye_delta, eye_delta) < 70.0 * 70.0) {
		for (int side = 0; side < 2; side++) {
			float x = (float(side) * 2.0 - 1.0) * half_track;
			vec3 back = vec3(x, seat_height - 0.25, seat_z);
			float cushion = seat_form(ray, local_pos, back, vec3(0.225, 0.29, 0.12));
			float headrest = seat_form(ray, local_pos, back + vec3(0.0, 0.30, 0.028), vec3(0.113, 0.105, 0.083));
			interior = mix(interior, vec3(0.078, 0.077, 0.070), max(cushion, headrest));
		}
		float driver = seat_form(ray, local_pos, vec3(-half_track, seat_height + 0.048, seat_z - 0.15), vec3(0.106, 0.14, 0.097));
		interior = mix(interior, vec3(0.108, 0.078, 0.061), driver * step(0.5, occupied));
	}
	float grazing = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	ALBEDO = mix(interior, vec3(0.14, 0.21, 0.24), grazing * 0.74);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = 1.055 * pow(ALBEDO, vec3(1.0 / 2.4)) - 0.055;
#endif
	METALLIC = 0.34;
	ROUGHNESS = 0.17;
	SPECULAR = 0.88;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.13;
}

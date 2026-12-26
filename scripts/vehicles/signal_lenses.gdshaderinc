// Zero keeps an untouched catalogue, parked or traffic material on its
// normal light schedule. Only a play-session car gets nonzero overrides.
uniform int manual_lamps = 0;
uniform vec4 flash_lenses = vec4(0.0);

float switched_lamps(float schedule) {
	return manual_lamps == 0 ? schedule : (manual_lamps > 0 ? 1.0 : 0.0);
}

vec3 signal_emission(int lens, vec3 point, vec3 base) {
	// Trim palette 9 is also used by dashboard legends and the bus number.
	// Flash only the surveyed lenses near the four corners.
	if (flash_lenses.x <= 0.0 || abs(point.x) < flash_lenses.x ||
			abs(point.z) < flash_lenses.y || point.y > 1.82) {
		return base;
	}
	float selected = point.z < 0.0 ? flash_lenses.z : flash_lenses.w;
	if (float(lens) != selected) {
		return base;
	}
	// Shared red rear lenses keep brake intensity underneath the pulse.
	return lens == 8 ? base + vec3(3.2, 0.13, 0.025) : vec3(4.7, 1.12, 0.045);
}

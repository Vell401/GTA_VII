#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

uniform float roof_height = 1.5;
varying float sun_band;
varying float side_window;

void vertex() {
	// The dark strip is densest at the top of the windshield and rear light.
	sun_band = smoothstep(roof_height - 0.145, roof_height - 0.032, VERTEX.y);
	side_window = smoothstep(0.65, 0.90, abs(NORMAL.x));
}

void fragment() {
	vec3 facing = normalize(VIEW);
	NORMAL = faceforward(normalize(NORMAL), -facing, NORMAL);
	float grazing = pow(1.0 - clamp(dot(NORMAL, facing), 0.0, 1.0), 2.6);
	float band = sun_band * (1.0 - side_window);
	vec3 laminate = mix(vec3(0.013, 0.030, 0.039), vec3(0.006, 0.015, 0.023), band);
	ALBEDO = vehicle_output(laminate);
	// Reflect the city's environment and transmit the seats and streetscape.
	METALLIC = 0.16;
	ROUGHNESS = 0.105;
	SPECULAR = 0.84;
	CLEARCOAT = 0.92;
	CLEARCOAT_ROUGHNESS = 0.10;
	ALPHA = clamp(0.44 + 0.12 * side_window + 0.23 * band + 0.35 * grazing, 0.0, 0.92);
}

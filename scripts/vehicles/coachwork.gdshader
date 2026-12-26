shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"
#include "res://scripts/vehicles/signal_lenses.gdshaderinc"

global uniform float city_twilight;

// The glTF atlas assigns each material a column. UV2 retains its PBR factors.
varying flat int slot;
varying flat float braking;
varying flat float running;
varying vec3 pigment;
varying vec3 panel_position;

void vertex() {
	panel_position = VERTEX;
	slot = int(floor(UV.x * 32.0));
	bool occupied = INSTANCE_CUSTOM.a > 0.60 && INSTANCE_CUSTOM.a < 0.80;
	braking = occupied && INSTANCE_CUSTOM.a > 0.70 ? 1.0 : 0.0;
	running = occupied ? 1.0 : 0.0;
	vec3 linear_rgb = (slot == 0 && occupied) ? INSTANCE_CUSTOM.rgb : COLOR.rgb;
	pigment = slot == 0 ? vehicle_paint_output(linear_rgb) : vehicle_output(linear_rgb);
	if (!occupied && slot >= 14 && slot <= 16) {
		VERTEX = vec3(0.0);
	}
}

float carbon_twill(vec3 position, vec3 dx, vec3 dy) {
	// Six-millimetre bundles cross two over and two under. The broad diagonal
	// outlasts the individual bundle crowns as their screen footprint shrinks.
	vec3 footprint = (abs(dx) + abs(dy)) * 168.0;
	float span = max(footprint.x, max(footprint.y, footprint.z));
	if (span >= 0.98) {
		return 0.0;
	}
	float fine = 1.0 - smoothstep(0.20, 0.48, span);
	float broad = 1.0 - smoothstep(0.48, 0.98, span);
	vec3 tow = position * 168.0;
	vec3 crown = -cos(TAU * tow);
	vec3 diagonal = sin(0.5 * PI * (tow.yzx - tow.zxy + vec3(0.5)));
	vec3 over = smoothstep(vec3(-0.5), vec3(0.5), diagonal);
	vec3 weave = 0.56 * fine * mix(crown.zxy, crown.yzx, over) + 0.44 * broad * diagonal;

	// Blend the three object-space projections over rolled edges and lips.
	vec3 weight = abs(cross(dx, dy));
	weight /= max(1e-12, max(weight.x, max(weight.y, weight.z)));
	weight *= weight;
	weight *= weight;
	return dot(weave, weight) / max(dot(weight, vec3(1.0)), 1e-6);
}

void fragment() {
	vec3 panel_dx = dFdx(panel_position);
	vec3 panel_dy = dFdy(panel_position);
	ALBEDO = pigment;
	METALLIC = slot == 0 ? 0.55 : UV2.x;
	ROUGHNESS = slot == 0 ? 0.21 : clamp(UV2.y, 0.07, 1.0);
	if (slot == 5) {
		float weave = carbon_twill(panel_position, panel_dx, panel_dy);
		ALBEDO = vehicle_output(COLOR.rgb * (1.0 + 0.21 * weave));
		ROUGHNESS -= 0.065 * weave;
	}
	float lamps = switched_lamps(running * city_twilight);
	if (slot == 7) {
		EMISSION = signal_emission(slot, panel_position, pigment * 0.31 + vehicle_output(vec3(0.82, 0.95, 1.0)) * (2.8 * lamps));
	} else if (slot == 8) {
		EMISSION = signal_emission(slot, panel_position, pigment * 0.11 + vec3(1.0, 0.032, 0.009) * (braking * 2.1 + 0.58 * lamps));
	} else if (slot == 9) {
		EMISSION = signal_emission(slot, panel_position, pigment * 0.12);
	}
}

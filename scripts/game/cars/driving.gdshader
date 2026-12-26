shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"
#include "res://scripts/vehicles/signal_lenses.gdshaderinc"

global uniform float city_twilight;
uniform vec4 paint;
uniform bool cockpit;
uniform bool braking;
uniform bool reversing;
uniform vec3 hub;
uniform float turn;
uniform bool avatar_driver = false;
varying flat int slot;
varying vec3 panel_position;

vec3 around_column(vec3 point, vec3 axis, float angle) {
	float c = cos(angle);
	return c * point + sin(angle) * cross(axis, point) + axis * dot(axis, point) * (1.0 - c);
}

void vertex() {
	panel_position = VERTEX;
	slot = int(floor(UV.x * 32.0));
	vec3 p = VERTEX - hub;
	// Wheel axis and trim slots follow the existing steering geometry in fittings.py.
	vec3 axis = vec3(0.0, 0.30, 0.9539392);
	float depth = dot(p, axis);
	float radius = length(p - axis * depth);
	// On the shared dashboard the rounded lip overlaps the gauge faces.
	// Recess only the leather in front of the column, leaving the rim intact.
	if (cockpit && slot == 10 && depth < -0.037 && abs(p.x) < 0.202) {
		VERTEX.z -= 0.043 * smoothstep(-0.15, -0.064, p.z);
	}
	bool rim = (slot == 10 || slot == 3) && abs(depth) < 0.036 && radius < 0.219;
	bool arm = (slot == 14 || slot == 16) && p.z < 0.26 && p.y < 0.10;
	if (rim || arm) {
		float angle = rim ? turn : turn * (1.0 - smoothstep(0.021, 0.215, p.z));
		VERTEX = hub + around_column(p, axis, angle);
		NORMAL = around_column(NORMAL, axis, angle);
	}
	if ((cockpit || avatar_driver) && slot >= 14 && slot <= 16) {
		// The low-detail traffic driver has a solid head around the camera.
		VERTEX = hub;
	}
}

void fragment() {
	NORMAL = faceforward(normalize(NORMAL), -normalize(VIEW), NORMAL);
	vec3 pigment = slot == 0 ? vehicle_paint_output(paint.rgb) : vehicle_output(COLOR.rgb);
	if (cockpit && !FRONT_FACING) {
		pigment = vehicle_output(vec3(.045, .052, .061));
	}
	ALBEDO = pigment;
	METALLIC = slot == 0 ? 0.55 : UV2.x;
	ROUGHNESS = slot == 0 ? 0.21 : clamp(UV2.y, 0.07, 1.0);
	float lamps = switched_lamps(city_twilight);
	if (slot == 7) {
		EMISSION = signal_emission(slot, panel_position, pigment * 0.31 + vehicle_output(vec3(0.82, 0.95, 1.0)) * (2.8 * lamps));
	} else if (slot == 8) {
		EMISSION = signal_emission(slot, panel_position, pigment * 0.11 + vec3(1.0, 0.032, 0.009) * ((braking ? 2.1 : 0.0) + 0.58 * lamps));
	} else if (slot == 9) {
		EMISSION = signal_emission(slot, panel_position, pigment * 0.12);
	} else if (slot == 18 && reversing) {
		EMISSION = vec3(1.0, 0.96, 0.85) * 1.6;
	}
}

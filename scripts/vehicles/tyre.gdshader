shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

// Half section width and rolling radius in metres. X is the wheel axle.
uniform vec2 tyre_size = vec2(0.11, 0.33);
varying flat int slot;
varying flat vec3 finish_pbr;
varying vec3 pigment;
varying flat float detail;
varying flat vec3 axle;
varying vec3 local_point;
varying vec3 radial;

void vertex() {
	slot = int(floor(UV.x * 32.0));
	finish_pbr = vehicle_finish(slot, UV2);
	pigment = vehicle_output(COLOR.rgb);
	if (slot == 2) {
		vec3 center = MODELVIEW_MATRIX[3].xyz;
		detail = 1.0 - smoothstep(16.0, 81.0, dot(center, center));
		axle = MODELVIEW_MATRIX[0].xyz;
		local_point = VERTEX;
		radial = mat3(MODELVIEW_MATRIX) * vec3(0.0, VERTEX.yz / tyre_size.y);
	} else if (slot == 23) {
		// Project up onto the wheel plane. The saddle follows the axle
		// through steering and bump, cancelling only the rotation about X.
		vec2 up = vec2(MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);
		float magnitude = dot(up, up);
		if (magnitude > 0.000001) {
			up *= inversesqrt(magnitude);
			mat2 unroll = mat2(up, vec2(-up.y, up.x));
			VERTEX.yz = unroll * VERTEX.yz;
			NORMAL.yz = unroll * NORMAL.yz;
		}
	}
}

void fragment() {
	ALBEDO = pigment;
	METALLIC = finish_pbr.x;
	ROUGHNESS = finish_pbr.y;
	SPECULAR = finish_pbr.z;
	if (slot == 2 && detail > 0.0) {
		float x = abs(local_point.x) / tyre_size.x;
		float r = length(local_point.yz) / tyre_size.y;
		// Differentiate Cartesian coordinates so the angular seam stays smooth.
		vec3 span = fwidth(local_point);
		float dx = span.x / tyre_size.x;
		float dr = length(span.yz) / tyre_size.y;
		float side = smoothstep(0.90, 1.01, x);
		float cut = 0.0;
		vec3 slope = vec3(0.0);
		if (x < 1.01) {
			// The inner drains follow the moulded recesses at 29% half width.
			float offset = x - (x < 0.46 ? 0.29 : 0.63);
			float drain = (1.0 - smoothstep(0.022 - 0.45 * dx, 0.048 + 0.45 * dx, abs(offset)))
					* (1.0 - smoothstep(0.06, 0.18, dx));
			vec3 outward = axle * sign(local_point.x);
			slope = 1.65 * sign(offset) * drain * (1.0 - drain) * outward;
			cut = drain;
			// An integer repeat count closes the swept shoulder blocks at ±pi.
			float footprint = dr * (52.0 / TAU) + 1.38 * dx;
			if (x > 0.34 && footprint < 0.55) {
				float angle = atan(local_point.z, local_point.y);
				float wave = fract(angle * (52.0 / TAU) + 1.38 * x + 0.5) - 0.5;
				float lip = 1.0 - smoothstep(0.035 - 0.42 * footprint,
						0.095 + 0.42 * footprint, abs(wave));
				float weight = smoothstep(0.34, 0.67, x) * (1.0 - side)
						* (1.0 - smoothstep(0.20, 0.55, footprint));
				cut = max(cut, lip * weight);
				slope += weight * sign(wave) * lip * (1.0 - lip)
						* (cross(axle, radial) + 0.45 * outward);
			}
		}
		float bead = r - (r > 0.858 ? 0.886 : 0.83);
		float rib = side * (1.0 - smoothstep(0.012, 0.045, dr))
				* (1.0 - smoothstep(0.003 - 0.4 * dr, 0.011 + 0.4 * dr, abs(bead)));
		slope += 0.60 * sign(bead) * rib * (1.0 - rib) * radial;
		NORMAL = normalize(NORMAL - detail * slope);
		ALBEDO *= 1.0 + detail * (0.18 * rib - 0.75 * cut);
		ROUGHNESS += detail * (0.10 * cut - 0.13 * rib - 0.08 * (1.0 - side));
	}
}

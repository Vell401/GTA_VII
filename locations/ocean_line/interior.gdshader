shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

global uniform float city_twilight;
uniform bool horizon = false;

// See tools/ocean_line/bake.py and the fleet's FINISHES lookup.
varying flat int slot;
varying flat vec3 finish_pbr;
varying vec3 local;
varying vec3 direction;

void vertex() {
	slot = int(floor(UV.x * 32.0));
	// horizon() uses the custom-colour slot for blue-grey panes, tan seat
	// backs and ivory roof equipment. Only the panes use the fleet glass.
	if (horizon && slot == 13 && COLOR.b > COLOR.r) {
		slot = 17;
	}
	finish_pbr = vehicle_finish(slot, UV2);
	local = VERTEX;
	direction = abs(NORMAL);
}

void fragment() {
	vec2 p = direction.y > max(direction.x, direction.z) ? local.zx :
			(direction.x > direction.z ? local.zy : local.xy);
	vec2 pixel = fwidth(p);
	float span = max(pixel.x, pixel.y);
	vec3 dye = COLOR.rgb;
	if (slot == 17) {
		// The distant shell has no saloon. Match its darker upper tint
		// and the row of ceiling diffusers visible through the near glass.
		float upper = smoothstep(2.36, 2.87, local.y);
		dye *= mix(0.39, 0.21, upper);
		EMISSION = vehicle_output(vec3(0.85, 0.53, 0.26)) * (0.09 + 0.43 * upper) * city_twilight;
	} else if (slot == 19) {
		float grain = p.y * 144.0 + 1.4 * sin(p.x * 9.0 + p.y * 24.0);
		dye *= 1.0 + (0.12 * sin(grain) + 0.06 * sin(grain * 3.2)) *
				(1.0 - smoothstep(0.002, 0.011, span));
	} else if (slot == 28 || slot == 29) {
		vec2 weave = sin(p * 1550.0);
		float yarn = weave.x * weave.y * (1.0 - smoothstep(0.0007, 0.0021, span));
		float repeat = p.x * 21.0 + 0.1 * sin(p.y * 22.0);
		float chevron = smoothstep(0.82, 0.99, sin(repeat * TAU)) *
				(1.0 - smoothstep(0.003, 0.013, span));
		dye *= 1.0 + 0.22 * yarn + 0.25 * chevron;
	} else if (slot == 30) {
		float chip = fract(sin(dot(floor(p * 230.0), vec2(5.33, 13.42))) * 1389.0);
		dye *= 1.0 + (chip - 0.5) * 0.33 * (1.0 - smoothstep(0.001, 0.0045, span));
	}
	ALBEDO = vehicle_output(dye);
	METALLIC = finish_pbr.x;
	ROUGHNESS = finish_pbr.y;
	SPECULAR = finish_pbr.z;
	if (slot == 23 || slot == 24 || slot == 25 || slot == 26) {
		ALBEDO = vehicle_paint_output(dye);
		CLEARCOAT = ENAMEL_COAT;
		CLEARCOAT_ROUGHNESS = ENAMEL_COAT_ROUGHNESS;
	}
	if (slot == 7 || slot == 22 || slot == 27) {
		EMISSION = vehicle_output(dye) * (slot == 27 ? 0.85 : 1.55);
	}
	if (slot == 9) {
		EMISSION = vehicle_output(dye) * 0.36;
	}
}

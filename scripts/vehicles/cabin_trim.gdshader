shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

// Keep the grain and fabric in metres as the vehicle turns. The palette and
// roughness come from the same GLB attributes as the exterior coachwork.
varying vec3 panel;
varying vec3 face;
varying flat int slot;
varying flat vec3 finish_pbr;

void vertex() {
	panel = VERTEX;
	face = abs(NORMAL);
	slot = int(floor(UV.x * 32.0));
	finish_pbr = vehicle_finish(slot, UV2);
}

vec2 panel_uv() {
	if (face.y > max(face.x, face.z)) {
		return panel.zx;
	}
	return face.x > face.z ? panel.zy : panel.xy;
}

float bands(float t, float width, float footprint) {
	float delta = abs(fract(t + 0.5) - 0.5);
	float aa = max(footprint * 0.52, 0.001);
	return 1.0 - smoothstep(width - aa, width + aa, delta);
}

void fragment() {
	vec2 p = panel_uv();
	vec2 pixel = fwidth(p);
	float span = max(pixel.x, pixel.y);
	vec3 dye = COLOR.rgb;
	if (slot == 19) {
		float y = p.y + 0.004 * sin(p.x * 9.0 + p.y * 28.0) + 0.002 * sin(p.x * 21.0);
		float grain = 0.12 * sin(y * 245.0 + 1.2 * sin(y * 83.0));
		grain += 0.085 * sin(y * 1250.0 + 1.6 * sin(y * 221.0)) * (1.0 - smoothstep(0.0007, 0.0024, span));
		dye *= 1.0 + grain * (1.0 - smoothstep(0.004, 0.012, span));
	} else if (slot == 20) {
		vec2 repeat = p / 0.106;
		vec2 aa = pixel / 0.106;
		float stripe = bands(repeat.x, 0.15, aa.x) + bands(repeat.y, 0.15, aa.y);
		vec3 tartan = mix(dye, vec3(0.076, 0.069, 0.038), 0.48 * stripe);
		float thread = max(bands(repeat.x + 0.3, 0.024, aa.x), bands(repeat.y + 0.3, 0.024, aa.y));
		tartan = mix(tartan, vec3(0.74, 0.60, 0.39), 0.64 * thread * (1.0 - smoothstep(0.003, 0.010, span)));
		dye = mix(tartan, dye * 0.83, smoothstep(0.013, 0.038, span));
	} else if (slot == 21) {
		float yarn = cos(p.x * 1650.0) * cos(p.y * 1800.0);
		dye *= 1.0 + 0.10 * yarn * (1.0 - smoothstep(0.0006, 0.0018, span));
	} else if (slot == 22) {
		EMISSION = vehicle_output(dye) * 1.55;
	}
	ALBEDO = vehicle_output(dye);
	METALLIC = finish_pbr.x;
	ROUGHNESS = finish_pbr.y;
	SPECULAR = finish_pbr.z;
}

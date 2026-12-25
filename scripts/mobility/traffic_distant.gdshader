shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

global uniform float city_twilight;
varying flat int slot;
varying flat vec3 finish_pbr;
varying flat float brake;
varying vec3 pigment;

void vertex() {
	// The single traffic surface contains paint, trim, wheels and glazing.
	slot = int(floor(UV.x * 32.0));
	finish_pbr = vehicle_finish(slot, UV2);
	pigment = slot == 0 ? vehicle_paint_output(INSTANCE_CUSTOM.rgb) : vehicle_output(COLOR.rgb);
	brake = INSTANCE_CUSTOM.a > 0.70 ? 2.1 : 0.0;
}

void fragment() {
	ALBEDO = pigment;
	METALLIC = finish_pbr.x;
	ROUGHNESS = finish_pbr.y;
	SPECULAR = finish_pbr.z;
	// Match the near body at the switch, including the reflection over
	// the painted belt line immediately below the side windows.
	CLEARCOAT = slot == 0 ? ENAMEL_COAT : 0.0;
	CLEARCOAT_ROUGHNESS = slot == 0 ? ENAMEL_COAT_ROUGHNESS : 0.125;
	if (slot == 17) {
		// Match the front pane of laminated_glass once the cabin fades out.
		ALBEDO = vehicle_output(vec3(0.013, 0.030, 0.039));
		METALLIC = 0.10;
		ROUGHNESS = 0.125;
		SPECULAR = 0.78;
		CLEARCOAT = 0.86;
	} else if (slot == 7) {
		EMISSION = pigment * 0.31 + vehicle_output(vec3(0.82, 0.95, 1.0)) * (2.8 * city_twilight);
	} else if (slot == 8) {
		EMISSION = pigment * 0.11 + vec3(1.0, 0.032, 0.009) * (brake + 0.58 * city_twilight);
	} else if (slot == 9) {
		EMISSION = pigment * 0.12;
	}
}

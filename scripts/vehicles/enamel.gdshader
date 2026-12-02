shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

// Both the cell streamer and moving traffic draw the same vehicle meshes.
uniform vec3 parked_paint;
varying vec3 enamel;

void vertex() {
	bool occupied = INSTANCE_CUSTOM.a > 0.60 && INSTANCE_CUSTOM.a < 0.80;
	enamel = vehicle_paint_output(occupied ? INSTANCE_CUSTOM.rgb : parked_paint);
}

void fragment() {
	ALBEDO = enamel;
	METALLIC = 0.55;
	ROUGHNESS = 0.21;
	CLEARCOAT = 0.94;
	CLEARCOAT_ROUGHNESS = 0.13;
}

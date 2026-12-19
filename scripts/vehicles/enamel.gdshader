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
	METALLIC = ENAMEL_METAL;
	ROUGHNESS = ENAMEL_ROUGHNESS;
	CLEARCOAT = ENAMEL_COAT;
	CLEARCOAT_ROUGHNESS = ENAMEL_COAT_ROUGHNESS;
}

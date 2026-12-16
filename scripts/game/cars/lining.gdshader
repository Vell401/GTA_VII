shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://scripts/vehicles/vehicle_color.gdshaderinc"

uniform vec4 paint;

void fragment() {
	// Most roofs and pillars are single-sided paint sheets in the parked fleet.
	// Give their inner side an upholstered finish, keeping the visible bonnet.
	NORMAL = faceforward(normalize(NORMAL), -normalize(VIEW), NORMAL);
	ALBEDO = FRONT_FACING ? vehicle_paint_output(paint.rgb) : vehicle_output(vec3(.045, .052, .061));
	METALLIC = FRONT_FACING ? .55 : 0.0;
	ROUGHNESS = FRONT_FACING ? .21 : .76;
	CLEARCOAT = FRONT_FACING ? .94 : 0.0;
	CLEARCOAT_ROUGHNESS = .13;
}

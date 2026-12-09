shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaflet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sweep = sin(TIME * 1.65 + at.x * 1.48 + at.z * .83);
	float flutter = sin(TIME * 3.9 + at.y * 3.5 + at.z * 1.9);
	float free_tip = pow(1.0 - UV.y, 1.6);
	VERTEX.x += (.017 * sweep + .008 * flutter) * free_tip;
	VERTEX.y += .011 * sweep * free_tip;
}

void fragment() {
	vec4 pigment = texture(leaflet, UV);
	ALBEDO = pigment.rgb * COLOR.rgb * 1.24;
	ROUGHNESS = .76;
	SPECULAR = .24;
	BACKLIGHT = pigment.rgb * .18;
	ALPHA = pigment.a;
	ALPHA_SCISSOR_THRESHOLD = .49;
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

varying float contact;

void vertex() {
	contact = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 sole = UV*2.0-1.0;
	float radius = dot(sole,sole);
	float edge = 1.0 - smoothstep(.44,1.0,radius);
	float occlusion = exp(-2.2*radius)*edge;
	ALBEDO = vec3(.002,.003,.004);
	ALPHA = .52*contact*occlusion;
}

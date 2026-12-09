shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 p = (UV-0.5)*2.;
	float foot = pow(abs(p.x),3.0)+pow(abs(p.y),3.0);
	float occlusion = 1.0-smoothstep(0.10,1.0,foot);
	ALBEDO = vec3(.024,.022,.020);
	ALPHA = .32*occlusion*occlusion;
}

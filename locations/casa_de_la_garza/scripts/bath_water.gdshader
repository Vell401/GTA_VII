shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform float running = 0.0;
varying vec3 local_point;
void vertex() { local_point = VERTEX; }
void fragment() {
	vec2 pos = local_point.xz;
	float distance_to_tap = length((pos-vec2(.36,-.045))*vec2(1.0,2.1));
	float angle = distance_to_tap*79.0-TIME*10.;
	float wave = sin(angle)*exp(-distance_to_tap*5.2)*running;
	float drift = sin(pos.y*32.+TIME*1.1)*cos(pos.x*39.-TIME*.7);
	ALBEDO = mix(vec3(.055,.175,.154),vec3(.20,.36,.29),.55+drift*.12+wave*.21);
	NORMAL_MAP = normalize(vec3(.014*drift+.085*wave,.012*drift+.064*cos(angle)*running*exp(-distance_to_tap*5.2),1.0))*.5+.5;
	ROUGHNESS = .18;
	SPECULAR = .71;
	ALPHA = .47+wave*.12;
}

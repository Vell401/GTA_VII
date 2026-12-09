shader_type spatial;
render_mode specular_schlick_ggx;
varying vec3 local_water;
void vertex() {
	local_water = VERTEX;
}
void fragment() {
	vec2 p = local_water.xz * vec2(8.63,16.63);
	float phase = TIME*0.52;
	float a = sin(p.x*3.1+sin(p.y*1.04+phase)+phase);
	float b = sin(p.y*2.7+sin(p.x*1.40-phase)-phase);
	float glancing = pow(1.0-max(0.0,dot(normalize(NORMAL),normalize(VIEW))),3.0);
	ALBEDO = mix(vec3(0.035,0.23,0.25),vec3(0.25,0.46,0.55),glancing);
	ALPHA = 0.22+glancing*0.24;
	ROUGHNESS = 0.23;
	METALLIC = 0.0;
	SPECULAR = 0.20;
	NORMAL_MAP = vec3(0.5+a*0.033,0.5+b*0.027,1.0);
}


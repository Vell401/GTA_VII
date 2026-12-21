shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/life/walker_rig.gdshaderinc"
global uniform float city_twilight;

void vertex() {
	rest_point = VERTEX;
	surface = int(floor(UV.x*32.0));
	identity = INSTANCE_CUSTOM.x;
	pigment = texelFetch(wardrobe,ivec2(surface,int(identity+.5)),0).rgb * UV.y;
	pose_walker(VERTEX,NORMAL,UV2,INSTANCE_CUSTOM);
}

void fragment() {
	vec3 p=rest_point;
	float lock=.5;
	float highlights=0.0;
	bool hair = surface == 7 || surface == 26 || surface == 27;
	if (portrait && hair) {
		float angle=atan(p.x-.007,-p.z-.007);
		float seed=fract(identity*.219);
		float part=angle*11.0+29.0*p.y+2.3*sin(7.0*p.y+angle+seed);
		lock+=.5*sin(part)*(1.0-smoothstep(.65,3.0,fwidth(part)));
		float strand=part*5.7+.51*cos(part);
		highlights=(1.0-smoothstep(.38,2.1,fwidth(strand)))*cos(strand);
	}
	float cut=float(hair);
	float roots=1.0-smoothstep(1.608,1.718,p.y);
	ALBEDO=pigment*(1.0+cut*(-.05+.13*lock-.05*roots+.046*highlights));
	ROUGHNESS=surface == 23 ? .3 : mix(.56,.55+.13*lock,cut);
	METALLIC=surface == 23 ? .62 : 0.0;
	SPECULAR=mix(.43,.34,cut);
	RIM=.10*cut;
	RIM_TINT=.81;
	float sky_facing=smoothstep(-.35,.8,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	EMISSION=pigment*city_twilight*cut*(.010+.026*sky_facing)*vec3(.88,.96,1.08);
}

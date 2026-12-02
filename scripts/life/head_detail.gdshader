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
	float angle=atan(p.x-.007,-p.z-.007);
	float seed=fract(identity*.219);
	float part=angle*11.0+29.0*p.y+2.3*sin(7.0*p.y+angle+seed);
	float lock=.5+.5*sin(part);
	float strand=part*5.7+.51*cos(part);
	float filtered=1.0-smoothstep(.38,2.1,fwidth(strand));
	float cut=surface == 7 ? 1.0 : 0.0;
	float roots=1.0-smoothstep(1.635,1.745,p.y);
	ALBEDO=pigment*(1.0+cut*(-.05+.13*lock-.05*roots+.046*filtered*cos(strand)));
	ROUGHNESS=mix(.56,.59+.14*lock,cut);
	SPECULAR=mix(.43,.34,cut);
	RIM=.13*cut;
	RIM_TINT=.81;
	float sky_facing=smoothstep(-.35,.8,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	EMISSION=pigment*city_twilight*cut*(.010+.026*sky_facing)*vec3(.88,.96,1.08);
}

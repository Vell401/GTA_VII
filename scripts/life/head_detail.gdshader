shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/life/walker_rig.gdshaderinc"
global uniform float city_twilight;
varying vec2 lock_uv;

void vertex() {
	rest_point = VERTEX;
	surface = int(floor(UV.x*32.0));
	identity = INSTANCE_CUSTOM.x;
	pigment = texelFetch(wardrobe,ivec2(surface,int(identity+.5)),0).rgb * UV.y;
	lock_uv = clamp((fract(UV2*16.)-.02)/.96, vec2(0), vec2(1));
	pose_walker(VERTEX,NORMAL,UV2,INSTANCE_CUSTOM);
}

void fragment() {
	vec3 p=rest_point;
	float lock=.5;
	float highlights=0.0;
	bool hair = surface == 7 || surface == 26 || surface == 27;
	vec3 hue = pigment;
	if (portrait && design >= 4 && surface == 7) {
		float t = lock_uv.y;
		float sweep = lock_uv.x + .017*sin(t*8.+lock_uv.x*13.);
		float fine = sweep*188.+1.9*sin(sweep*52.-t*3.);
		float visibility = 1.-smoothstep(.82,3.,fwidth(fine));
		highlights = (sin(fine)+.46*cos(1.7*fine))*visibility;
		lock += .4*cos(41.*sweep+2.*t)*(1.-smoothstep(.5,2.6,fwidth(41.*sweep)));
		hue *= .74+.26*smoothstep(.04,.44,t)+.27*highlights;
	} else if (portrait && hair) {
		float angle=atan(p.x-.007,-p.z-.007);
		float seed=fract(identity*.219);
		float part=angle*11.0+29.0*p.y+2.3*sin(7.0*p.y+angle+seed);
		lock+=.5*sin(part)*(1.0-smoothstep(.65,3.0,fwidth(part)));
		float strand=part*5.7+.51*cos(part);
		highlights=(1.0-smoothstep(.38,2.1,fwidth(strand)))*cos(strand);
	}
	float cut=float(hair);
	float roots=1.0-smoothstep(1.608,1.718,p.y);
	ALBEDO=hue*(1.0+cut*(-.05+.13*lock-.05*roots+.046*highlights));
	ROUGHNESS=surface == 23 ? .3 : mix(.56,.50+.13*lock+.036*highlights,cut);
	METALLIC=surface == 23 ? .62 : 0.0;
	SPECULAR=mix(.43,.26+.076*highlights,cut);
	RIM=.10*cut;
	RIM_TINT=.81;
	float sky_facing=smoothstep(-.35,.8,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	EMISSION=pigment*city_twilight*cut*(.010+.026*sky_facing)*vec3(.88,.96,1.08);
}

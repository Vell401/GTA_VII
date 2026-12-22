shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/life/walker_rig.gdshaderinc"
#include "res://scripts/life/expression.gdshaderinc"
global uniform float city_twilight;
uniform sampler2D club_prints : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	rest_point = VERTEX;
	surface = int(floor(UV.x*32.0));
	identity = INSTANCE_CUSTOM.x;
	pigment = texelFetch(wardrobe,ivec2(surface,int(identity+.5)),0).rgb * UV.y;
	if (portrait && VERTEX.y > 1.445 && VERTEX.z < -.047 && int(floor(UV2.x*16.)) == 2) {
		express_face(VERTEX,rest_point,surface,UV.y,INSTANCE_CUSTOM);
		if (surface == 2 || surface == 26) {
			// Rigidly skinned brows reserve the weight fractions for a
			// UV along the arch. Reuse the rest varying for this surface.
			rest_point.xy = clamp((fract(UV2*16.)-.02)/.96, vec2(0), vec2(1));
			rest_point.z = 2.;
		}
	}
	pose_walker(VERTEX,NORMAL,UV2,INSTANCE_CUSTOM);
}

float seam(float x, float half_width, float aa) {
	return 1.0 - smoothstep(half_width,half_width+aa,abs(x));
}

float line_segment(vec2 p, vec2 a, vec2 b, float radius, float aa) {
	vec2 ab = b-a;
	vec2 d = p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.0,1.0);
	return 1.0-smoothstep(radius,radius+aa,length(d));
}

float sail_badge(vec2 p, float aa) {
	// Mainsail, triangular jib and the two painted chines of the bay club mark.
	vec2 sail = p - vec2(-.045,.0);
	float left = smoothstep(-aa,aa,sail.x);
	float right = 1.0-smoothstep(-aa,aa,sail.x*.68+sail.y-.57);
	float bottom = smoothstep(-aa,aa,sail.y-.02);
	float mast = line_segment(p,vec2(-.10,-.04),vec2(-.10,.65),.027,aa);
	float jib = smoothstep(-aa,aa,-p.x-.16)*smoothstep(-aa,aa,p.y+.13)*
		smoothstep(-aa,aa,p.x*.95-p.y+.43);
	float hull = line_segment(p,vec2(-.52,-.18),vec2(.55,-.11),.049,aa);
	float wave = seam(p.y+.35-.035*cos(7.5*p.x),.021,aa)*(1.0-smoothstep(.43,.58,abs(p.x)));
	return clamp(left*right*bottom+jib+mast+hull+wave,0.0,1.0);
}

void fragment() {
	vec3 base = pigment;
	vec3 p = rest_point;
	float aa = max(.0002,max(fwidth(p.x),fwidth(p.y)));
	float front = 1.0-smoothstep(-.075,-.022,p.z);
	float back = smoothstep(.045,.085,p.z);
	float side = abs(p.x);
	float height = 0.0;
	float gloss = .77;
	float reflectivity = .36;
	float skin = (surface == 0 || surface == 28 || surface == 29 || surface == 1) ? 1.0 : 0.;
	float reflection = 0.;
	if (surface == 8) {
		vec3 trim = texelFetch(wardrobe,ivec2(10,int(identity+.5)),0).rgb;
		float y = p.y;
		float seed = fract(identity*.61803);
		// Individually dyed fronts and sleeves share the seam geometry of each cut.
		if (design == 1) {
			float stripe_hem = smoothstep(1.032,1.048,y);
			float banded = stripe_hem*(1.0-smoothstep(1.304,1.317,y));
			vec3 under = texelFetch(wardrobe,ivec2(9,int(identity+.5)),0).rgb;
			// Average the two stripes by area once their spacing falls below a pixel.
			float stripe = .18 + .55*.076;
			if (!distant) {
				float repeat_y = (y-1.026)*22.5;
				float width = aa*22.5;
				float doublet = seam(fract(repeat_y)-.42,.090,width) +
					.55*seam(fract(repeat_y)-.73,.038,width);
				stripe = mix(doublet,stripe,smoothstep(.04,.48,width));
			}
			base = mix(base,under,stripe*banded*.88);
			float yoke = smoothstep(1.322,1.332,y+.30*side*side);
			base = mix(base,base*.69+trim*.16,yoke);
			if (!distant) {
				vec3 ink = texelFetch(wardrobe,ivec2(15,int(identity+.5)),0).rgb;
				float badge = sail_badge(vec2((p.x-.079)/.057,(y-1.292)/.061),aa/.061);
				base = mix(base,ink,badge*front);
				float team = sail_badge(vec2(p.x/.145,(y-1.25)/.122),aa/.122);
				base = mix(base,trim,team*back*.86);
			}
		} else if (!distant && design == 0) {
			float front_panel = 1.0-smoothstep(.055,.078,side);
			float yarn = seam(fract((p.x+seed*.35)*48.0)-.5,.04,aa*48.0);
			base *= 1.0 - .082*yarn - .06*front_panel*front;
			float badge = sail_badge(vec2((p.x+.110)/.042,(y-1.210)/.045),aa/.045);
			base = mix(base,trim,badge*front*.86);
			float yoke = seam(y-(1.331+.28*p.x*p.x),.0025,aa);
			float pleat = seam(abs(p.x)-(.014+.07*max(0.0,1.31-y)),.0016,aa);
			base *= 1.0-back*(.24*yoke+.17*pleat*smoothstep(.94,1.04,y));
		} else if (!distant && design == 2) {
			vec2 crest = (p.xy-vec2(.083,1.269))/.058;
			float letter = max(line_segment(crest,vec2(-.32,.46),vec2(-.36,-.45),.10,aa/.058),
				line_segment(crest,vec2(-.38,-.46),vec2(.28,-.38),.10,aa/.058));
			base = mix(base,trim,letter*front);
			float yoke = seam(y-(1.331+.28*p.x*p.x),.003,aa);
			base *= 1.0-.17*yoke;
		} else if (!distant && (design == 5 || design == 9)) {
			// A repeated pattern in rest space. Sample gradients before
			// wrapping so a tile boundary doesn't pull a distant mip.
			vec2 uv = vec2(p.x+.62*p.z, -p.y)*(design==5 ? 3.8 : 2.45);
			vec2 tile = vec2(design==5 ? 1.0 : 0.0,1.0);
			float mask = textureGrad(club_prints,(tile+fract(uv))*.5,dFdx(uv)*.5,dFdy(uv)*.5).r;
			base = mix(base,trim,mask*(design==5 ? .87 : .66));
		} else if (design == 10 && back > .05) {
			vec2 q = vec2(p.x,y-1.256);
			float disk = 1.0-smoothstep(.078,.078+aa,length(q));
			float stripe = seam(mod(q.y-.014*sin(q.x*51.0),.026)-.013,.006,aa);
			float water = stripe*step(-.075,q.y)*step(q.y,.014)*step(side,.126);
			base = mix(base,vec3(.90,.32,.073),back*disk*step(.015,q.y));
			base = mix(base,vec3(.93,.73,.46),water*back);
		}
		if (!distant && (design == 0 || design == 2 || design == 8) && back > .05) {
			// Viewed from behind +X lies to the wearer's right. Project the ink
			// into rest space so it stays sewn to the panel as the chest turns.
			vec2 patch = design==8 ? vec2(p.x/.238+.5,(1.346-y)/.268) : vec2(p.x/.210+.5,(1.338-y)/.217);
			vec2 atlas = (clamp(patch,vec2(.004),vec2(.996))+vec2(float(design==8),0.0))*.5;
			vec4 mark = texture(club_prints,atlas);
			float border = step(0.0,min(patch.x,patch.y))*step(max(patch.x,patch.y),1.0);
			// Keep the bottom row of cloth swatches out of the badge mips.
			border *= 1.0-smoothstep(.935,.97,patch.y);
			base = mix(base,mark.rgb,mark.a*border*back*.86);
			height += .0008*mark.a*border;
		}
		if (portrait) {
			float lower = 1.0-smoothstep(1.02,1.255,y);
			float flank = smoothstep(.085,.18,side);
			float bias = sin(53.0*p.x+1.6*sin(17.0*y+seed*3.0));
			float pinch = sin(89.0*y+23.0*side+2.6*sin(17.0*p.x));
			height += .0019*lower*bias + .0013*flank*pinch;
			base *= 1.0+.042*lower*bias+.039*flank*pinch;
		}
	} else if (surface == 9 && design == 6) {
		float cream = seam(mod(p.y,.034)-.017,.007,aa);
		base = mix(base,texelFetch(wardrobe,ivec2(22,int(identity+.5)),0).rgb,
				mix(cream,.41,smoothstep(.003,.014,aa)));
	} else if (portrait && (surface == 11 || surface == 12)) {
		float seam_outer = seam(p.z-.023,.0019,aa)*smoothstep(.126,.157,side);
		float rest_y = design == 1 ? .635 : .129;
		float edge = seam(p.y-rest_y,.0016,aa);
		float gathers = exp(-12.0*abs(p.y-.47))+exp(-21.0*abs(p.y-.145));
		float ripple = sin(67.0*p.y+46.0*side+4.0*sin(18.0*p.z));
		height = .0027*ripple*gathers+.0009*seam_outer;
		base *= 1.0-.27*seam_outer-.15*edge+.059*ripple*gathers;
	} else if (portrait && (surface == 2 || surface == 26) && p.z > 1.) {
		float slant = (surface == 26 ? .025 : .1)*p.y;
		float comb = 302.*(p.x-slant+.011*sin(29.*p.x+p.y));
		float hairs = sin(comb)*(.5+.5*cos(.38*comb))*(1.-smoothstep(.47,3.,fwidth(comb)));
		float edge = surface == 26 ? p.y : abs(p.y*2.-1.);
		float fade = smoothstep(.50,1.05,edge+.38*hairs);
		if (surface == 2) {
			// The shortest hairs point up at the bridge of the nose.
			fade = max(fade,1.-smoothstep(-.02,.16,p.x+.038*hairs));
		}
		vec3 complexion = texelFetch(wardrobe,ivec2(0,int(identity+.5)),0).rgb;
		base = mix(base*(1.+.63*hairs),complexion,.025+.39*fade);
		gloss = .76;
	} else if (portrait && surface == 3) {
		base = eye_color(p, base, texelFetch(wardrobe,ivec2(4,int(identity+.5)),0).rgb, reflection);
		gloss = .38;
		reflectivity = .18;
	} else if (skin > .5) {
		gloss = .61;
		if (portrait && p.y > 1.444 && p.z < -.045) {
			vec2 uv = vec2(.5+p.x/.20,(1.658-p.y)/.22);
			vec4 detail = texture(portrait_detail,uv);
			float face = 1.-smoothstep(-.091,-.045,p.z);
			float near = 1.-smoothstep(.0006,.0019,aa);
			float grain = (detail.b-.5)*near;
			float amount = design == 6 ? 1.02 : .82;
			float centre = (1.-smoothstep(.009,.039,side))*smoothstep(1.528,1.552,p.y);
			float relief = detail.a-.5;
			height = (.00059*relief+.000058*grain)*face*near;
			// Compatibility applies albedo modulation in sRGB space.
			if (OUTPUT_IS_SRGB) {
				amount *= .56;
				grain *= .58;
				detail.g *= .65;
			}
			base *= mix(vec3(1.),vec3(1.,.85,.78),detail.g*face);
			// Keep the shadowed side of the nose warm, with a cooler
			// glancing reflection on the brow, cheek and lower eyelid.
			float shade = (detail.r-.86)*amount+.33*grain;
			base *= max(vec3(.09),1.+face*(shade*vec3(.92,1.,1.09)));
			gloss = .61-.087*centre+.21*grain;
			reflectivity = .28;
			if (surface == 28) {
				base *= vec3(.79,.71,.67);
				gloss = .56;
				height *= .4;
			}
			if (surface == 1 || surface == 29) {
				float grooves = sin(2160.*p.x+sin(1030.*p.x+192.*p.y)+94.*p.y);
				base *= 1.+.07*grooves*near;
				height = (.000026*grooves+.000052*grain)*near;
				gloss = surface == 29 ? .34 : .47;
				reflectivity = .38;
			}
			if (surface == 0 && (design == 7 || design == 4)) {
				float stubble = smoothstep(.021,.060,side)*(1.-smoothstep(1.49,1.55,p.y));
				base *= 1.-stubble*(.22+.66*grain);
			}
		}
	} else if (portrait && surface == 21 && p.y >= 2.) {
		// Upper teeth only appear behind the lips at the peak of a greeting.
		float teeth = smoothstep(2.23,2.52,p.y)*(1.-smoothstep(.22,.47,p.z));
		base = mix(vec3(.058,.009,.009),vec3(.39,.30,.24),teeth);
	} else if (surface == 16 || surface == 23 || surface == 31) {
		gloss = .32;
	} else if (surface < 7 || surface == 20) {
		gloss = surface == 4 ? .33 : .54;
	} else if (surface == 13 || surface == 14 || surface == 17) {
		gloss = surface == 14 ? .86 : .60;
	}
	float cloth = float(surface >= 8 && surface <= 12);
	if (portrait && cloth > .5) {
		vec2 weave=vec2(p.x+.61*p.z,p.y+.26*p.z)*1.95;
		vec2 textile=textureGrad(club_prints,fract(weave)*.5+vec2(0.,.5),
				dFdx(weave)*.5,dFdy(weave)*.5).gb;
		float thread = (surface == 11 ? textile.y : textile.x)-.48;
		float grain = thread*(1.0-smoothstep(.002,.006,aa));
		base *= 1.0+.80*grain;
		gloss -= .19*grain;
		height += .00088*grain;
		if (design == 8 && surface == 10) {
			// Soft leather sleeves, lower sheen at the striped cuffs.
			gloss = mix(gloss,.48+.21*grain,smoothstep(.94,.97,p.y));
		}
	}
	if (portrait && (cloth > .5 || (skin > .5 && p.y > 1.444 && p.z < -.045))) {
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 n = normalize(NORMAL);
		vec3 axis_x = cross(dy,n), axis_y = cross(n,dx);
		float determinant = dot(dx,axis_x);
		NORMAL=normalize(max(abs(determinant),1e-8)*n -
			sign(determinant)*(dFdx(height)*axis_x+dFdy(height)*axis_y));
	}
	ALBEDO=base;
	ROUGHNESS=gloss;
	SPECULAR=reflectivity;
	METALLIC=(surface == 16 || surface == 23 || surface == 31) ? .65 : 0.0;
	BACKLIGHT=base*skin*vec3(.29,.146,.11);
	float sky_facing = smoothstep(-.45,.82,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	EMISSION=base*city_twilight*(.011+skin*(.035+.067*sky_facing))*vec3(.87,.98,1.10);
	EMISSION+=base*(1.0-city_twilight)*skin*vec3(.059,.046,.039);
	EMISSION += vec3(1.5,1.38,1.23)*reflection;
	if (surface == 6) {
		// The pinpoint catchlights on the iris remain visible under an awning.
		EMISSION+=base*mix(.36,.055,city_twilight);
	}
}

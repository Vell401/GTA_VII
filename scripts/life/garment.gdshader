shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/life/walker_rig.gdshaderinc"
#include "res://scripts/life/expression.gdshaderinc"
global uniform float city_twilight;
uniform sampler2D club_prints : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face_fibres : filter_linear_mipmap, repeat_enable;
uniform bool stow_basket = false;
varying flat int grooming;

// Only the two close-up forearms of a seated player use these values.
// Radius zero leaves every street material and the walking hero alone.
uniform vec4 driver_wheel = vec4(0.);
uniform vec3 driver_scale = vec3(1.);
uniform vec4 driver_grips = vec4(0.);
#ifdef COCKPIT_ARMS
uniform float side_view;
varying float sleeve_hide;
#endif

void wheel_hand(inout vec3 p, inout vec3 n, vec3 local, vec3 rest_normal, float side, float marker) {
	// Boardwalk has no separate finger joints. Bend the existing rows
	// of phalanges around the 15 mm rim, with the thumb on the near side.
	vec2 grip = side < 0. ? driver_grips.xy : driver_grips.zw;
	vec3 axis = vec3(0., .30, .9539392);
	vec3 radial = vec3(grip.x, grip.y * .9539392, -.30 * grip.y);
	radial = normalize(radial - side * cross(axis, radial) * (local.z + .025) / driver_wheel.w);
	vec3 tangent = side * cross(axis, radial);
	bool short_cut = design >= 3 && design <= 5;
	float shift = design == 3 ? .011 : design == 5 ? .004 : design == 16 ? .024 : 0.;
	float palm = .286 + shift - .018 * (1. - smoothstep(.743, .800, local.y));
	float thickness = clamp(.033 + .78 * (abs(local.x) - palm), .0168, .052);
	float fold = short_cut ? (local.y - .826) * 42. : (local.y - .810) * 34.;
#ifdef COCKPIT_ARMS
	float angle = clamp(fold, -2.48, 1.22);
	if (fract(marker * 16.) > .5) {
		float reach = clamp((.850 - local.y) / (short_cut ? .041 : .055), 0., 1.);
		float center = .277 + shift - .024 * reach;
		thickness = clamp(.027 + mix(.23, .78, smoothstep(.16, .42, reach)) * (center - abs(local.x)), .017, .043);
		angle = 1.04 + 1.30 * reach;
		radial = normalize(radial - tangent * (.048 + .042 * reach));
		rest_normal.xy *= -1.;
	}
	float bend = 1. - smoothstep(.845, .878, local.y);
#else
	float thumb = smoothstep(.058, .076, -local.z) * smoothstep(.775, .800, local.y);
	float angle = mix(clamp(fold, -2.63, 1.26), 2.43, thumb);
	float bend = 1. - smoothstep(.838, .878, local.y);
#endif
	vec3 outwards = radial * cos(angle) + axis * sin(angle);
	vec3 along = axis * cos(angle) - radial * sin(angle);
	vec3 at = driver_wheel.xyz + radial * driver_wheel.w + outwards * thickness;
	p = mix(p, at / driver_scale, bend);
	vec3 normal = outwards * (rest_normal.x * side) + along * rest_normal.y - tangent * rest_normal.z;
	n = normalize(mix(n, normal * driver_scale, bend));
}

void vertex() {
	rest_point = VERTEX;
	surface = int(floor(UV.x*32.0));
	identity = INSTANCE_CUSTOM.x;
	// Occlusion is baked in linear light. Compatibility multiplies
	// palette colours in sRGB, so compensate before interpolation.
	float shade = OUTPUT_IS_SRGB ? sqrt(UV.y) : UV.y;
	vec4 dye = texelFetch(wardrobe,ivec2(surface,int(identity+.5)),0);
	int options = int(round(255.*dye.a));
	grooming = options >> 3;
	pigment = dye.rgb * shade;
	if (portrait && VERTEX.y > 1.445 && VERTEX.z < -.047 && int(floor(UV2.x*16.)) == 2) {
		express_face(VERTEX,rest_point,surface,UV.y,UV2,INSTANCE_CUSTOM);
	}
	if (portrait && (surface == 2 || surface == 26)) {
		// Follow the beard around to the ears beyond the frontal mask.
		rest_point.xy = clamp((fract(UV2*16.)-.02)/.96,vec2(0),vec2(1));
		rest_point.z = VERTEX.y > 1.578 ? 2. : 3.;
	}
	vec3 local = VERTEX;
	vec3 rest_normal = NORMAL;
	pose_walker(VERTEX,NORMAL,UV2,INSTANCE_CUSTOM,options & 7);
	// Look5 has a woven basket sewn into the same draw as the hand.
	// Collapse only its triangles when this wearer needs both hands.
	if (stow_basket && int(floor(UV2.x*16.)) == 4 && local.y < .84 && surface != 0) {
		VERTEX = vec3(0.);
	} else if (driver_wheel.w > 0.) {
		int bone = int(floor(UV2.x*16.));
		if ((bone == 4 || bone == 6) && local.y < .878) {
			wheel_hand(VERTEX, NORMAL, local, rest_normal, bone == 4 ? -1. : 1., UV2.y);
		} else if ((design == 4 || design == 12) && bone == 1 && int(floor(UV2.y*16.)) == 1 && local.z > .089) {
			// Rigid messenger bag, canvas pack and board. Keep the straps.
			VERTEX = vec3(0.);
		}
	}
	if (portrait && (surface == 3 || (design == 7 && local.y > 1.465 &&
			(surface == 0 || surface == 28 || surface == 2 || surface == 5)))) {
		// Both corneas see a common light direction. Interpolate the
		// local view ray, not the uneven normals of each small eyelid.
		vec4 head = texelFetch(joint_poses, ivec2(4,int(INSTANCE_CUSTOM.y+.5)),0);
		vec3 view = -(MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
		vec3 ray = turn_quat(vec4(-head.xyz,head.w), normalize(view * mat3(MODELVIEW_MATRIX)));
		UV2 = ray.xy;
		if (design == 7) {
			// Project the opaque face onto the two brass frames.
			vec3 eye = local-vec3(0.,1.578,0.);
			float z = -.137+3.6*eye.x*eye.x-.11*eye.y;
			UV = eye.xy+ray.xy*((eye.z-z)/max(.26,-ray.z));
		}
	}
#ifdef WALKER_FADE
#ifdef COCKPIT_ARMS
	vec3 eye_pos = (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
	float near_eye = 1. - smoothstep(.085, .162, length(eye_pos));
	float shoulder = smoothstep(1.127, 1.222, local.y);
	sleeve_hide = max(max(near_eye, shoulder), side_view);
#else
	cover = lens_cover(INSTANCE_CUSTOM.y,VERTEX);
#endif
#endif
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
#ifdef WALKER_FADE
#ifdef COCKPIT_ARMS
	fade_pixel(FRAGCOORD.xy, sleeve_hide);
#else
	fade_pixel(FRAGCOORD.xy,cover);
#endif
#endif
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
	float mouth_bounce = 0.;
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
			vec2 crest = (p.xy-vec2(.083,1.269))*vec2(-1.,1.)/.058;
			float letter = max(line_segment(crest,vec2(-.32,.46),vec2(-.36,-.45),.10,aa/.058),
				line_segment(crest,vec2(-.38,-.46),vec2(.28,-.38),.10,aa/.058));
			base = mix(base,trim,letter*front);
			float yoke = seam(y-(1.331+.28*p.x*p.x),.003,aa);
			base *= 1.0-.17*yoke;
		} else if (!distant && (design == 5 || design == 9 || design == 16)) {
			// A repeated pattern in rest space. Sample gradients before
			// wrapping so a tile boundary doesn't pull a distant mip.
			vec2 uv = vec2(p.x+.62*p.z, -p.y)*(design==5 ? 3.15 : 2.45);
			vec2 tile = vec2(design==5 ? 1.0 : 0.0,1.0);
			float mask = textureGrad(club_prints,(tile+fract(uv))*.5,dFdx(uv)*.5,dFdy(uv)*.5).r;
			base = mix(base,trim,mask*(design==5 ? .95 : .66));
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
	} else if (surface == 9 && (design == 6 || design == 13)) {
		float cream = seam(mod(p.y,.034)-.017,.007,aa);
		base = mix(base,texelFetch(wardrobe,ivec2(22,int(identity+.5)),0).rgb,
				mix(cream,.41,smoothstep(.003,.014,aa)));
	} else if (portrait && (surface == 11 || surface == 12)) {
		if (surface == 12 && (design == 6 || design == 7) && p.y < .16) {
			base = texelFetch(wardrobe,ivec2(11,int(identity+.5)),0).rgb*vec3(1.19,1.18,1.13);
		}
		float seam_outer = seam(p.z-.023,.0019,aa)*smoothstep(.126,.157,side);
		float rest_y = design == 1 ? .635 : .129;
		float edge = seam(p.y-rest_y,.0016,aa);
		float gathers = exp(-12.0*abs(p.y-.47))+exp(-21.0*abs(p.y-.145));
		float ripple = sin(67.0*p.y+46.0*side+4.0*sin(18.0*p.z));
		height = .0027*ripple*gathers+.0009*seam_outer;
		base *= 1.0-.27*seam_outer-.15*edge+.059*ripple*gathers;
	} else if (portrait && (surface == 2 || surface == 26) && p.z > 1.) {
		bool beard = surface == 26;
		bool brow = p.z < 2.5;
		float slant = (beard ? .016 : (brow ? mix(.026,.173,p.x) : -.142))*p.y;
		vec2 comb = vec2(p.x-slant+.008*sin(25.*p.x+p.y),p.y);
		vec2 fibres = texture(face_fibres,comb*(beard ? vec2(3.1,.94) : vec2(.64,.36))).rg-.5;
		float hairs = clamp(3.1*fibres.x+1.27*fibres.y,-1.,1.);
		float edge = abs(p.y*2.-1.);
		float fade = smoothstep(.29,1.09,edge+.31*hairs);
		fade = max(fade,1.-smoothstep(-.02,.215,p.x+.063*hairs));
		vec3 complexion = texelFetch(wardrobe,ivec2(0,int(identity+.5)),0).rgb;
		float opacity = brow ? .025+.65*fade : .055+.72*fade;
		if (beard) {
			float stubble = smoothstep(.068,.355,abs(p.x-.5)+.021*hairs);
			float tip = smoothstep(.0,.28,p.y+.084*hairs)*(1.-smoothstep(.53,1.0,p.y+.094*hairs));
			opacity = 1.-tip*mix(.82,.22,stubble);
			complexion *= mix(1.02,1.30,p.y);
		}
		base = mix(base*(1.+.83*hairs),complexion*.69,opacity);
		gloss = .76;
	} else if (surface == 26) {
		base = mix(base,texelFetch(wardrobe,ivec2(0,int(identity+.5)),0).rgb,.49);
	} else if (portrait && surface == 3) {
		base = eye_color(p, base, texelFetch(wardrobe,ivec2(4,int(identity+.5)),0).rgb, UV2, city_twilight, reflection);
		gloss = .31;
		reflectivity = .135;
	} else if (skin > .5) {
		gloss = .61;
		// Shape the two neck tendons and the hollow above the clavicle
		// across the shared collar seam, in the unposed body frame.
		if (portrait && surface == 0 && p.y > 1.31 && p.y < 1.47 && p.z < -.018) {
			float neck = smoothstep(1.31,1.36,p.y)*(1.-smoothstep(1.436,1.47,p.y));
			neck *= (1.-smoothstep(-.046,-.018,p.z))*(1.-smoothstep(.064,.102,side));
			neck *= 1.-smoothstep(.0008,.0032,aa);
			float tendon = side-.009-.36*(p.y-1.346);
			float ridge = 1.-smoothstep(.001,.013,abs(tendon));
			float hollow = 1.-smoothstep(.002,.021,length(vec2(p.x,p.y-1.358)));
			float bone = 1.-smoothstep(.0,.012,abs(p.y-1.346-.27*side));
			height = neck*(.00085*ridge+.00081*bone-.00146*hollow);
			base *= 1.+neck*(.031*ridge+.037*bone-.15*hollow);
		}
		if (portrait && p.y > 1.444 && p.z < -.045) {
			vec2 uv = complexion_uv(p.xy);
			vec4 detail = texture(portrait_detail,uv);
			float face = 1.-smoothstep(-.091,-.045,p.z);
			float near = 1.-smoothstep(.0006,.0019,aa);
			float grain = (detail.b-.5)*near;
			float amount = design == 6 ? .98 : .9;
			float centre = (1.-smoothstep(.009,.039,side))*smoothstep(1.528,1.552,p.y);
			float relief = detail.a-.5;
			if (grooming == 1) {
				// Blend the low-frequency flush without moving facial occlusion.
				vec2 q = vec2(p.x/.20 + .5,(1.658-p.y)/.22);
				vec4 marks = texture(portrait_detail,clamp(q,vec2(.014),vec2(.986))*.5);
				float sun = (1.-smoothstep(.013,.032,abs(p.y-1.552)))*face;
				detail.r = mix(detail.r,min(detail.r,marks.r),sun);
				detail.g = mix(detail.g,marks.g,sun);
			} else if (grooming == 2) {
				float beard = (1.-smoothstep(1.512,1.54,p.y-.35*side))*face;
				float lips = 1.-smoothstep(.90,1.34,length((p.xy-vec2(0.,1.515))/vec2(.032,.014)));
				float stubble = beard*(1.-lips)*(.83+.9*grain);
				base *= 1.-vec3(.41,.34,.26)*stubble;
				relief += .31*stubble*grain;
			} else if (grooming == 3) {
				detail.g = min(1.,detail.g*1.35+.09);
				amount *= .74;
			}
			height += (.00085*relief+.000063*grain)*face*near;
			// Compatibility applies albedo modulation in sRGB space.
			if (OUTPUT_IS_SRGB) {
				amount *= .48;
				grain *= .51;
				detail.g *= .48;
			}
			// Low frequencies in the pore channel describe cooler beard
			// and orbital zones. Keep the warm bridge and ear cartilage.
			base *= mix(vec3(1.),vec3(1.02,.835,.775),detail.g*face);
			// Keep the shadowed side of the nose warm, with a cooler
			// glancing reflection on the brow, cheek and lower eyelid.
			float shade = (detail.r-.86)*amount+.14*grain;
			base *= max(vec3(.09),1.+face*(shade*vec3(.93,1.,1.11)));
			base.b *= 1.+.55*grain*face;
			// A soft grazing sheen breaks up the matte edge of the
			// cheek. Fade with the pore map before switching to mid LOD.
			float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
			float sheen = edge*edge*near*face;
			base += sheen*vec3(.051,.035,.026);
			gloss = .56-.098*centre+.18*grain;
			reflectivity = .30;
			if (surface == 28) {
				base *= OUTPUT_IS_SRGB ? vec3(.94,.91,.89) : vec3(.86,.80,.76);
				base *= 1.-.84*smoothstep(.18,.20,-p.z);
				gloss = .56;
				height *= .4;
			}
			if (surface == 1 || surface == 29) {
				// Lip coordinates follow the roll from the wet seam
				// towards the dry vermilion border as the mouth opens.
				vec2 lip = clamp((fract(UV2*16.)-.02)/.96,vec2(0.),vec2(1.));
				float grooves = sin(125.*lip.x+sin(71.*lip.x+3.*lip.y)+3.*lip.y);
				float border = smoothstep(.64,1.,lip.y+.045*grooves*near);
				float corner = smoothstep(.019,.032,side);
				vec3 tint = texelFetch(wardrobe,ivec2(0,int(identity+.5)),0).rgb;
				base *= (.82+.18*smoothstep(.03,.46,lip.y))*(1.+.064*grooves*near);
				base = mix(base,tint*.82,max(.60*border,.4*corner));
				height = (.000044*grooves+.000052*grain)*near;
				gloss = (surface == 29 ? .28 : .41) + .13*border;
				reflectivity = .395;
			}
		}
	} else if (portrait && surface == 21 && p.y >= 2.) {
		// The occluded corners remain dark. Curve the upper incisor
		// edge, reveal a little tongue below it during open vowels.
		float gap = smoothstep(2.21,2.59,p.y);
		float opening = 1.-smoothstep(.48,.85,side);
		float incisor = abs(fract(3.43*p.x)-.5);
		float teeth = smoothstep(.09,.20,p.z)*(1.-smoothstep(.41,.54,p.z+.22*p.x*p.x+.13*incisor));
		float enamel = .78+.21*smoothstep(.005,.11,.5-incisor);
		float tongue = smoothstep(.57,.76,p.z)*(1.-smoothstep(.73,.97,p.z));
		base = vec3(.037,.005,.006)+vec3(.119,.021,.027)*tongue*gap*opening;
		base = mix(base,vec3(.57,.49,.415)*enamel,gap*teeth*opening);
		// The recessed strip faces away from the sky. A little indirect
		// light reaches the upper teeth, fading towards the lip corners.
		if (OUTPUT_IS_SRGB) base = sqrt(base);
		mouth_bounce = gap*opening*(OUTPUT_IS_SRGB ? .25+.24*teeth : .048+.122*teeth);
		gloss = .48;
	} else if (portrait && surface == 21 && design == 6 && p.y > 1.20 && p.y < 1.38) {
		gloss = .26;
		reflectivity = .6;
	} else if (portrait && ((surface == 21 && design == 5 && p.y > 1.51 && p.z < -.11)
			|| (surface == 30 && design == 16 && p.y > 1.54))) {
		// The dark acetate shade has a broad sky reflection across its top.
		float sky = smoothstep(1.569,1.586,p.y-.004*VIEW.y);
		base *= vec3(.45,.51,.63);
		base += vec3(.030,.042,.054)*sky*(1.-city_twilight);
		gloss = .23;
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
		float thread = (surface == 11 ? textile.y : textile.x)-(OUTPUT_IS_SRGB ? .718 : .48);
		float grain = thread*(1.0-smoothstep(.002,.006,aa));
		base *= 1.0+.80*grain;
		gloss -= .19*grain;
		height += .00088*grain;
		if (design == 8 && surface == 10) {
			// Soft leather sleeves, lower sheen at the striped cuffs.
			gloss = mix(gloss,.48+.21*grain,smoothstep(.94,.97,p.y));
		}
	}
	if (portrait && ((cloth > .5 && p.y < 1.48) || surface == 13 || surface == 14)) {
		// One additional filtered swatch provides wear at two scales.
		// Preserve the dye around recesses, lift it on knees and cuffs.
		vec2 worn = vec2(p.x+.72*p.z,p.y+.27*p.z)*2.65;
		vec2 wear = textureGrad(club_prints,.5+.5*fract(worn),dFdx(worn)*.5,dFdy(worn)*.5).gb
				-(OUTPUT_IS_SRGB ? .718 : .48);
		float wash = .39*wear.x+.23*wear.y;
		base *= 1.+wash;
		if (surface == 11 || surface == 12) {
			float knee = 1.-smoothstep(.0,.104,abs(p.y-.50+.034*wear.y));
			float cuff = 1.-smoothstep(.03,.127,abs(p.y-(design == 3 ? .268 : .154)));
			float denim = design == 7 || design == 9 ? .27 : 1.;
			float fade = clamp(knee*front*.50+cuff*.37+.13*side,0.,1.)*denim;
			if (OUTPUT_IS_SRGB) fade *= .54;
			base *= 1.+fade*(.53+wear.y);
			base += vec3(.026,.030,.037)*fade;
			if (design == 3) {
				float grit = max(0.,wear.y+.66*wear.x+.05)*(knee*front+cuff);
				base = mix(base,vec3(.27,.166,.081),.58*grit);
			}
		} else if (surface == 8 || surface == 9) {
			float shoulder = smoothstep(1.306,1.431,p.y);
			float elbow = (1.-smoothstep(.0,.122,abs(p.y-1.122)))*smoothstep(.191,.25,side);
			base *= 1.+(.16+wear.y*.34)*(shoulder+elbow);
			if (design == 3) {
				float dust = smoothstep(.01,.47,wear.x+.31*wear.y);
				base *= 1.-dust*(.41-.34*smoothstep(.86,1.305,p.y));
			}
		} else if (p.y < .23) {
			float toe = 1.-smoothstep(-.165,-.078,p.z);
			float grime = clamp(.13+wear.y+.45*wear.x,0.,.75);
			base = mix(base,vec3(.24,.17,.115),(.25+.51*toe)*grime);
			gloss = clamp(gloss+.17*wear.x,.4,.9);
		}
	}
	if (portrait && design == 5 && (surface == 17 || surface == 18 || surface == 10) && p.y < .61) {
		// Crossed willow canes alternate over and under the horizontal braid.
		vec2 q = vec2(p.z+.51*p.x,p.y)*vec2(113.,209.);
		float braid = cos(TAU*q.y+.76*sin(PI*q.x))*.5 + .5*cos(PI*q.x)*sin(PI*q.y);
		braid *= 1.-smoothstep(.0012,.0052,aa);
		base *= 1.+.32*braid;
		height = .00085*braid;
		cloth = 1.;
	}
	if (portrait && design == 7 && ((p.y > 1.523 && (surface == 0 || surface == 28)) || surface == 2 || surface == 3 || surface == 5)) {
		vec2 q = vec2((abs(UV.x)-.042)/.028,(UV.y-.001)/.017);
		q.x -= .10*q.y;
		float rim = length(q*q);
		float lens = (1.-smoothstep(.76,1.,rim))*(1.-smoothstep(.57,.84,length(UV2)));
		vec2 reflected = UV2 - vec2(5.8*UV.x,4.2*UV.y);
		float skyline = smoothstep(-.10,.10,reflected.y-.24*reflected.x);
		float streak = 1.-smoothstep(.0,.062,abs(reflected.x+.52*reflected.y-.35));
		base *= mix(vec3(1.),vec3(.945,.916,.896),lens);
		base += lens*vec3(.008,.015,.022)*(skyline+.46*streak)*(1.-.68*city_twilight);
		if (surface == 3) reflection *= 1.-.29*lens;
	}
	if (portrait && (cloth > .5 || (skin > .5 && p.y > 1.31 && p.z < -.018))) {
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
	EMISSION += base*mouth_bounce*(1.-.91*city_twilight);
	if (surface == 6) {
		// The pinpoint catchlights on the iris remain visible under an awning.
		EMISSION+=base*mix(.36,.055,city_twilight);
	}
}

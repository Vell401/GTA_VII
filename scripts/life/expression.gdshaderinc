// Two texels describe a close-up. All displacements happen in head space
// before skinning. The distance tiers use the static expression.
uniform sampler2D portrait_detail : filter_linear_mipmap, repeat_disable;

// Named portraits and ordinary route cuts use the same head templates.
// Keep a gutter at the cell edges, including at the short-range LOD exit.
vec2 complexion_uv(vec2 p) {
	vec2 uv = clamp(vec2(.5+p.x/.20,(1.658-p.y)/.22),vec2(.014),vec2(.986));
	if (design == 6 || design == 1) return uv*.5;
	if (design == 13 || design == 16) return uv*.25+vec2(.5,.75);
	if (design == 15) return uv*.25+vec2(.5);
	if (design == 14) return uv*.25+vec2(.75,.5);
	if (design == 0 || design >= 8) return uv*.5+vec2(.5,0);
	if (design == 7) return uv*.5+vec2(0,.5);
	if (design == 3) return uv*.25+vec2(.5);
	if (design == 5) return uv*.25+vec2(.5,.75);
	return uv*.25+vec2(.75,.5);
}

// Upper and lower lid edges share the same curved seam at full closure.
// The lower lid follows the cheek, the upper lid follows vertical gaze.
void eyelids(inout vec3 p, inout vec3 rest, int part, float dye, float row,
		vec4 motion, vec4 face, float cheek, float tension) {
	float t = (abs(p.x)-.035)/.018;
	float canthus = (design == 6 || design == 1 || design == 11 || design == 14) ? .00137*smoothstep(.08,1.,t) : 0.;
	float slant = .00160*t+canthus;
	float lid = 1.57545+slant+.00236*t*t+.00072*cheek;
	float blink = motion.z + .15*sign(p.x)*motion.z*(1.-motion.z);
	float rim = part == 28 ? 1.-smoothstep(.72,1.,dye) : 1.;
	float low = 1.-smoothstep(1.575,1.581,p.y-slant);
	float follow = face.y*mix(.010,.006,low);
	float lift = (.0022*cheek+.0021*tension)*low - (.0016*tension+.0006*cheek)*(1.-low);
	float radius = max(0.,1.-t*t);
	float before = p.y + rim*(follow+lift*radius);
	float shut = blink*rim;
	p.y = mix(before,lid,shut);
	// Slide over the bulge of the eyeball, preserving lid thickness.
	p.z -= (.0018*shut+.00083*shut*(1.-shut))*radius;
	if (part == 5) {
		// Slide the lash over the cornea. Preserve its silhouette even
		// when the upper and lower margins meet in a full blink.
		p.y += blink*clamp((before-1.578-slant)*.135,-.00059,.00126);
		p.z -= blink*(.0011+.0017*radius);
	} else if (part == 28) {
		// Reserve the cheek depth interpolator for the moving lash line.
		rest.z = -.16-.04*(1.-smoothstep(.65,.778,dye))*blink;
	}
	if (part == 3) {
		// Project the iris on the deformed sclera, independently of
		// eye opening. Keep the two pupils focused on the same target.
		rest.xy = vec2(p.x-.0349*sign(p.x),p.y-1.57869)-face.xy*.0162;
		rest.z = (fract(row*16.)-.5)/.48;
	}
}

void express_face(inout vec3 p, inout vec3 rest, int part, float dye, vec2 packed_uv, vec4 motion) {
	float y = p.y-1.578;
	if (part == 23 || part == 25 || (part == 21 && y > -.04) || (part == 30 && design == 16)) return;
	int row = int(motion.y+.5);
	vec4 face = texelFetch(joint_poses, ivec2(28,row), 0);
	// One-sided smile, lip funnel / compression, inner brow, eyelid tension.
	vec4 act = texelFetch(joint_poses, ivec2(29,row), 0);
	float side = abs(p.x);
	float bias = act.x * smoothstep(0.,.025,side)*sign(p.x);
	float smile = face.z*(1.-.52*bias);
	float jaw = face.w;
	float cheek = clamp(.82*smile+.24*act.w,0.,1.);
	if (part == 3 || part == 5 || part == 28) {
		eyelids(p,rest,part,dye,packed_uv.x,motion,face,cheek,act.w);
		return;
	}
	float front = 1.-smoothstep(-.095,-.048,p.z);
	if (y > -.008) {
		// Inner lift, outer lift and furrow are different movements.
		float brow = smoothstep(.007,.017,y)*(1.-smoothstep(.031,.050,y));
		float arch = front*brow*(1.-smoothstep(.048,.072,side));
		float outer = smoothstep(.012,.050,side);
		float lift = motion.w*mix(.0045,.0076,outer) + act.z*(.006-.008*outer);
		lift += .0031*bias*(1.-.55*outer) - .00135*motion.z;
		p.y += arch*lift;
		p.x += sign(p.x)*arch*(1.-outer)*min(0.,act.z)*.0031;
		p.z -= arch*(.31*lift+.0016*act.w);
		return;
	}
	float pad = smoothstep(-.061,-.028,y)*(1.-smoothstep(-.023,-.008,y));
	pad *= smoothstep(.015,.038,side)*(1.-smoothstep(.053,.081,side))*front;
	p.y += .0053*pad*cheek;
	p.z -= .0031*pad*cheek;
	p.x += .0013*pad*cheek*sign(p.x);
	if (y > -.037) return;

	float x = p.x/((design == 6 || design == 1 || design == 11 || design == 14) ? .031 : .029);
	float centre = max(0.,1.-x*x);
	float corner = smoothstep(.005,.028,side)*(1.-smoothstep(.031,.051,side));
	float mouth = smoothstep(-.095,-.073,y)*(1.-smoothstep(-.057,-.039,y))*front;
	float funnel = max(act.y,0.);
	float press = max(-act.y,0.);
	float lower = 1.-smoothstep(-.079,-.055,y);
	float seam = -.064 + .002*x*x - .0009*x;
	float seal = .0;
	if (part == 1 || part == 29 || part == 21) {
		float v = clamp((fract(packed_uv.y*16.)-.02)/.96,0.,1.);
		lower = float(part == 29);
		if (part == 21) {
			lower = v;
			rest.x = x;
			rest.y = 2.+jaw;
			rest.z = v;
		} else {
			seal = .18*press*(1.-.5*v);
		}
	}
	float wide = .0052*smile - .0014*jaw - .0046*funnel;
	p.x += mouth*(wide*corner*sign(p.x) - .0012*act.x*centre);
	p.y += mouth*(smile*(.0078*corner-.00039*centre) - .0017*funnel*corner);
	p.y -= seal*(y-seam)*centre;
	p.z += (.0016*smile*corner - (.0046*funnel+.0013*jaw-.00082*press)*centre)*mouth;
	// Hinge the chin backwards, with less travel at the corners. The
	// recessed mouth follows both edges continuously from top to bottom.
	float chin = (1.-smoothstep(.027,.070,side))*front;
	float opening = max(centre*mouth, smoothstep(.074,.10,-y)*chin);
	p.y += jaw * opening * mix(.00175,-.0098,lower);
	p.z += .0028*jaw*lower*chin;
}

// The iris sits behind a glossy cornea. Move the reflection across it
// as the camera passes the face. Distances below are in millimetres.
vec3 eye_color(vec3 point, vec3 white, vec3 iris, vec2 angle, float dusk, out float reflection) {
	vec2 uv = point.xy*1000.;
	vec2 iris_plane = uv - .78*angle;
	vec4 stroma = texture(portrait_detail, .875 + clamp(iris_plane*.01545,vec2(-.12),vec2(.12)));
	float d = length(iris_plane);
	float aa = max(.13, fwidth(d)*.60);
	float lower = 1.-smoothstep(-4.,4.,uv.y);
	vec3 amber = iris*(.32+1.22*lower)*(.23+stroma.r*1.53);
	amber += vec3(.105,.058,.021)*(stroma.g*.80+stroma.b);
	amber *= .095+.905*stroma.a;
	float radius = 3.39+.78*dusk;
	float pupil = smoothstep(radius-aa,radius+aa,d);
	vec3 lens = mix(vec3(.006,.003,.004),amber,pupil);
	vec2 sky = uv - angle*3.28;
	lens += vec3(.027,.041,.061)*smoothstep(.8,2.4,sky.y+.17*sky.x);
	float edge = smoothstep(7.34-aa,7.56+aa,d);
	float corner = smoothstep(8.,18.,abs(uv.x));
	white *= mix(vec3(.69,.69,.68),vec3(.47,.29,.26),corner);
	vec3 color = mix(lens,white,edge);
	float shadow = smoothstep(-.35,.93,point.z);
	color *= 1.-.54*shadow-.19*(1.-smoothstep(-1.,-.53,point.z));
	float light = length((sky-vec2(2.10,1.82))*vec2(.84,1.14));
	reflection = 1.-smoothstep(.61-aa,1.04+aa,light);
	reflection += .28*(1.-smoothstep(.18-aa,.61+aa,length(sky+vec2(2.03,1.58))));
	float wet = 1.-smoothstep(.024,.14,abs(point.z+.89));
	reflection += .152*wet*(1.-corner);
	reflection *= (1.-smoothstep(.49,2.4,aa))*(1.-.64*shadow)*(1.-.56*dusk);
	return color;
}

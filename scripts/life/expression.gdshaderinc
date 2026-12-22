// One extra pose texel per close-up. The deformed features stay in head
// space until pose_walker applies the same transform as the skull.
uniform sampler2D portrait_detail : filter_linear_mipmap, repeat_disable;

void express_face(inout vec3 p, inout vec3 rest, int part, float dye, vec4 motion) {
	vec4 face = texelFetch(joint_poses, ivec2(28, int(motion.y+.5)), 0);
	float side = abs(p.x);
	float y = p.y-1.578;
	float smile = face.z;
	float jaw = face.w;
	// Keep the frames and earrings rigid. Only vertices on the front of
	// the head are processed, not hair, hands or clothing.
	if (part == 23 || part == 25 || (part == 21 && y > -.04)) {
		return;
	}
	if (part == 3 || part == 5 || part == 28) {
		float t = (side-.035)/.018;
		float lid = 1.5755+.00165*t+.0021*t*t;
		float blink = motion.z;
		float squeeze = .071+max(smile,0.)*.115 + max(-motion.w,0.)*.27;
		float close = mix(squeeze,1.,blink);
		float edge = part == 28 ? 1.-smoothstep(.72,1.,dye) : 1.;
		float low = 1.-smoothstep(-.003,.003,y-.0016*t);
		float follow = face.y*.009 + smile*low*.0014;
		p.y = mix(p.y+follow*edge,lid,close*edge*(part == 5 ? .90 : 1.));
		p.z -= .0010*blink*edge*(1.-t*t);
		if (part == 3) {
			// Project the iris onto the curved sclera AFTER closing the lids.
			// The pupil keeps its diameter and disappears under the lash line.
			rest.xy = vec2(p.x-.0347*sign(p.x),p.y-1.57835)-face.xy*.0155;
			// Signed height inside the eyelid. Preserve its curved edges
			// in the rest varying for the waterline and lash shadow.
			float aperture = max(.08,pow(max(.001,1.-t*t),.8));
			float height = (y+.0002-.0016*t) / aperture;
			float depth = design == 6 || design == 1 ? .00515 : .00445;
			rest.z = height/(height < 0. ? depth*(1.+.16*t) : .00615*(1.-.21*t));
		}
		return;
	}
	float front = 1.-smoothstep(-.095,-.048,p.z);
	float brow = smoothstep(.007,.017,y)*(1.-smoothstep(.026,.048,y));
	float arch = 1.-smoothstep(.042,.069,side);
	float asymmetry = 1.+.27*sign(p.x);
	p.y += front*brow*arch*(motion.w*.006*asymmetry-.001*motion.z);
	// Lift the cheek and outer corners together. Preserve the seam shared
	// by both lips as the lower jaw opens.
	float cheek = smoothstep(-.059,-.029,y)*(1.-smoothstep(-.026,-.004,y));
	cheek *= smoothstep(.016,.039,side)*(1.-smoothstep(.055,.078,side))*front;
	p.y += .0040*cheek*smile;
	p.z -= .0026*cheek*smile;
	float x = p.x/((design == 6 || design == 1) ? .031 : .029);
	float line = -.064 + .002*x*x - .0009*x;
	float centre = max(0.,1.-x*x);
	float corner = smoothstep(.003,.028,side)*(1.-smoothstep(.030,.050,side));
	float mouth = smoothstep(-.099,-.069,y)*(1.-smoothstep(-.060,-.039,y))*front;
	p.y += smile*mouth*(.0069*corner*(1.-.27*sign(p.x))-.00045*centre);
	p.x += .0039*smile*mouth*corner*sign(p.x);
	p.z += .0013*smile*mouth*corner;
	float lower = 1.-smoothstep(-.078,-.059,y);
	if (part == 1 || part == 29 || part == 21) {
		lower = float(y < line);
		if (part == 21) {
			rest.y = 2.+jaw;
			rest.z = lower;
		}
	}
	float chin = (1.-smoothstep(.029,.073,side))*front;
	float opening = max(centre*mouth, smoothstep(.074,.10,-y)*chin);
	p.y += jaw * opening * mix(.0013,-.0073,lower);
	p.z += .0017*jaw*lower*chin;
}

// Iris fibres, shaded limbal ring and two sky reflections. There is no
// transparent cornea pass. All distances below are in millimetres.
vec3 eye_color(vec3 point, vec3 white, vec3 iris, out float reflection) {
	vec2 uv = point.xy*1000.;
	float d = length(uv);
	float aa = max(.13, fwidth(d)*.60);
	float angle = atan(uv.y,uv.x+.0001);
	float fibres = sin(37.*angle+.7*sin(14.*angle)+.8*d) * (1.-smoothstep(.18,.62,aa));
	float lower = 1.-smoothstep(-4.,4.,uv.y);
	float corona = 1.-smoothstep(.28,1.3,abs(d-4.1-.24*fibres));
	vec3 amber = iris*(.44+.79*lower+.24*fibres) + vec3(.07,.032,.006)*corona;
	amber *= 1.-.80*smoothstep(5.25,6.7,d);
	float pupil = smoothstep(3.02-aa,3.02+aa,d);
	vec3 lens = mix(vec3(.006,.003,.004),amber,pupil);
	lens += vec3(.038,.049,.064)*smoothstep(.6,3.3,uv.y+.12*uv.x);
	float edge = smoothstep(7.10-aa,7.10+aa,d);
	float corner = smoothstep(8.,18.,abs(uv.x));
	white *= mix(vec3(.66,.65,.63),vec3(.48,.31,.26),corner);
	vec3 color = mix(lens,white,edge);
	float shadow = smoothstep(-.35,.93,point.z);
	color *= 1.-.61*shadow-.25*(1.-smoothstep(-1.,-.53,point.z));
	float light = length((uv-vec2(2.35,1.74))*vec2(.83,1.20));
	reflection = 1.-smoothstep(.69-aa,1.16+aa,light);
	reflection += .32*(1.-smoothstep(.16-aa,.57+aa,length(uv+vec2(2.27,3.62))));
	float wet = 1.-smoothstep(.024,.14,abs(point.z+.89));
	reflection += .18*wet*(1.-corner);
	reflection *= (1.-smoothstep(.42,1.75,aa))*(1.-.63*shadow);
	return color;
}

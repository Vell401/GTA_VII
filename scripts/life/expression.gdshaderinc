// One extra pose texel per close-up. The deformed features stay in head
// space until pose_walker applies the same transform as the skull.
uniform sampler2D portrait_detail : filter_linear_mipmap, repeat_disable;

// Named portraits and ordinary route cuts use the same head templates.
// Keep a gutter at the cell edges, including at the short-range LOD exit.
vec2 complexion_uv(vec2 p) {
	vec2 uv = clamp(vec2(.5+p.x/.20,(1.658-p.y)/.22),vec2(.014),vec2(.986));
	if (design == 6 || design == 1) return uv*.5;
	if (design == 0 || design >= 8) return uv*.5+vec2(.5,0);
	if (design == 7) return uv*.5+vec2(0,.5);
	if (design == 3) return uv*.25+vec2(.5);
	if (design == 5) return uv*.25+vec2(.5,.75);
	return uv*.25+vec2(.75,.5);
}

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
		bool lea = design == 6 || design == 1;
		float canthus = lea ? .00137*smoothstep(.08,1.,t) : 0.;
		float lid = 1.5755+.00165*t+.0021*t*t+canthus;
		// A slight difference in lead between the lids vanishes at
		// full closure. Keep the two lines together on every blink.
		float blink = motion.z + .11*sign(p.x)*motion.z*(1.-motion.z);
		float squeeze = .071+max(smile,0.)*.115 + max(-motion.w,0.)*.27;
		float close = mix(squeeze,1.,blink);
		float edge = part == 28 ? 1.-smoothstep(.72,1.,dye) : 1.;
		float low = 1.-smoothstep(-.003,.003,y-.0016*t-canthus);
		float follow = face.y*.009 + smile*low*.0014;
		p.y = mix(p.y+follow*edge,lid,close*edge*(part == 5 ? .90 : 1.));
		p.z -= .0010*blink*edge*(1.-t*t);
		if (part == 3) {
			// Project the iris onto the curved sclera AFTER closing the lids.
			// The pupil keeps its diameter and disappears under the lash line.
			rest.xy = vec2(p.x-.0347*sign(p.x),p.y-1.57835)-face.xy*.0155;
			// Signed height inside the eyelid. Preserve its curved edges
			// in the rest varying for the waterline and lash shadow.
			float aperture = max(.08,pow(max(.001,1.-t*t),lea ? .93 : .8));
			float height = (y+.0002-.0016*t-canthus)/aperture - .00021*sign(p.x) - (lea ? .00062 : -.00032)*t;
			float depth = lea ? .00515 : .00445;
			float top = lea ? .00645 : ((design == 3 || design == 4 || design == 2) ? .00545 : .0059);
			rest.z = height/(height < 0. ? depth*(1.+.16*t) : top*(1.-.21*t));
		}
		return;
	}
	float front = 1.-smoothstep(-.095,-.048,p.z);
	float brow = smoothstep(.007,.017,y)*(1.-smoothstep(.026,.048,y));
	float arch = 1.-smoothstep(.042,.069,side);
	float asymmetry = 1.+.27*sign(p.x);
	// The underside of the brow follows a squint. Its outer end lifts
	// farther than the glabella during an acknowledgement.
	arch *= .72+.34*smoothstep(.014,.045,side);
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
	p.x += (.0044*smile-.0022*jaw)*mouth*corner*sign(p.x);
	p.z += (.0015*smile*corner-.0019*jaw*centre)*mouth;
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

// The iris sits behind a glossy cornea. Move the reflection across it
// as the camera passes the face. Distances below are in millimetres.
vec3 eye_color(vec3 point, vec3 white, vec3 iris, vec2 angle, float dusk, out float reflection) {
	vec2 uv = point.xy*1000.;
	vec2 iris_plane = uv - .67*angle;
	vec4 stroma = texture(portrait_detail, .875 + clamp(iris_plane*.0165,vec2(-.12),vec2(.12)));
	float d = length(iris_plane);
	float aa = max(.13, fwidth(d)*.60);
	float lower = 1.-smoothstep(-4.,4.,uv.y);
	vec3 amber = iris*(.27+.94*lower)*(.44+stroma.r*1.14);
	amber += vec3(.096,.048,.013)*(stroma.g*.82+stroma.b);
	amber *= .15+.85*stroma.a;
	float radius = 2.85+.89*dusk;
	float pupil = smoothstep(radius-aa,radius+aa,d);
	vec3 lens = mix(vec3(.006,.003,.004),amber,pupil);
	vec2 sky = uv + angle*3.4;
	lens += vec3(.043,.057,.086)*smoothstep(.6,3.3,sky.y+.16*sky.x);
	float edge = smoothstep(6.91-aa,7.08+aa,d);
	float corner = smoothstep(8.,18.,abs(uv.x));
	white *= mix(vec3(.66,.65,.63),vec3(.48,.31,.26),corner);
	vec3 color = mix(lens,white,edge);
	float shadow = smoothstep(-.35,.93,point.z);
	color *= 1.-.61*shadow-.25*(1.-smoothstep(-1.,-.53,point.z));
	float light = length((sky-vec2(2.38,1.43))*vec2(.82,1.11));
	reflection = 1.-smoothstep(.65-aa,1.1+aa,light);
	reflection += .34*(1.-smoothstep(.2-aa,.65+aa,length(sky+vec2(2.09,2.4))));
	float wet = 1.-smoothstep(.024,.14,abs(point.z+.89));
	reflection += .112*wet*(1.-corner);
	reflection *= (1.-smoothstep(.49,2.4,aa))*(1.-.64*shadow)*(1.-.56*dusk);
	return color;
}

// One wardrobe row per route occupant, one short-lived pose row per near figure.
// Both body and haircut use the same head joint when somebody turns to look.
uniform sampler2D wardrobe : source_color, filter_nearest, repeat_disable;
uniform sampler2D joint_poses : filter_nearest, repeat_disable;
uniform bool distant = false;
uniform bool portrait = false;
uniform bool vary_head = false;
uniform int design = 0;
varying vec3 rest_point;
varying vec3 pigment;
varying flat int surface;
varying flat float identity;

#ifdef WALKER_FADE
varying flat float cover;

// The same screen pixel must survive or disappear on every overlapping
// part, including both sides of a curl. Leave light-space geometry intact.
float lens_cover(float row, inout vec3 point) {
	if (IN_SHADOW_PASS) return 0.;
	float amount = 1. - texelFetch(joint_poses, ivec2(1,int(row+.5)),0).a;
	if (amount >= 1.) point = vec3(0.);
	return amount;
}

void fade_pixel(vec2 pixel, float amount) {
	if (amount > 0.) {
		float grain = fract(52.982 * fract(dot(floor(pixel),vec2(.06711056,.00583715))));
		if (grain < amount) discard;
	}
}
#endif

vec3 turn_quat(vec4 q, vec3 point) {
	return point + 2.0 * cross(q.xyz, cross(q.xyz, point) + q.w * point);
}

vec3 pitch(vec3 p, float angle) {
	float s = sin(angle), c = cos(angle);
	return vec3(p.x, c*p.y-s*p.z, s*p.y+c*p.z);
}

// The same stance, heel roll and ankle path as the close rig, solved in
// the sagittal plane. A direction pair replaces per-joint inverse angles.
vec3 far_pitch(vec3 value, vec2 turn) {
	return vec3(value.x, turn.x*value.y-turn.y*value.z, turn.y*value.y+turn.x*value.z);
}

void far_leg(int joint, vec3 p, vec3 n, float phase, float moving, bool sitting,
		vec3 hips, float lead, float support, out vec3 posed, out vec3 normal) {
	bool right = joint >= 10;
	int part = right ? joint-10 : joint-7;
	float side = right ? 1.0 : -1.0;
	float t = fract(phase/TAU + (right ? .5 : 0.0));
	float swing = clamp((t-.62)/.38, 0.0, 1.0);
	// Match WALK_STRIDES and _footfall, including the two seam tangents.
	float stride = design == 4 ? 1.19 : design == 5 ? 1.02 : design == 3 ? 1.09 :
			design == 2 ? 1.18 : design == 1 ? 1.11 : design == 11 ? 1.09 :
			design == 12 ? 1.21 : design == 13 ? 1.10 : design == 14 ? 1.24 :
			design == 15 ? 1.13 : design == 16 ? 1.07 : 1.16;
	float arc = swing*(1.0-swing);
	float travel = t-.31-smoothstep(0.0,1.0,swing);
	float lift = 1.20*arc*arc*(1.27-.54*swing)*stride/1.16;
	lift += .14*(1.0-moving)*max(0.0, -side*support);
	float roll = .25*(1.0-smoothstep(0.0,.1426,t)) - .53*smoothstep(.4154,.62,t)
			+ .78*smoothstep(0.0,.88,swing);
	roll *= moving;
	vec2 turn = vec2(cos(roll), sin(roll));
	float contact = roll > 0.0 ? .09 : -.17;
	float width = .115-.034*moving + (design == 3 ? .011 : design == 4 ? -.009 : 0.);
	vec3 ankle = vec3(side*width, .105+lift*moving,
			.018 + stride*travel*moving + side*.056*(1.0-moving)*lead - (sitting ? .365 : 0.0));
	ankle.y += max(0.0, contact*turn.y - .10*(1.0-turn.x));
	ankle.z += .10*turn.y + contact*(1.0-turn.x);
	vec3 pivot = vec3(side*.090,.105,.018);
	vec3 dest = ankle;
	if (part < 2) {
		vec2 delta = ankle.yz - hips.yz;
		float square = dot(delta, delta);
		float inv = inversesqrt(max(.001,square));
		vec2 axis = delta*inv;
		float along = min(.407, (square+.00804)*.5*inv);
		vec2 thigh = axis*along + vec2(-axis.y,axis.x)*sqrt(max(0.0,.165649-along*along));
		vec2 dir;
		vec2 rest;
		if (part == 0) {
			pivot = vec3(side*.090,.906,.006);
			dest = hips;
			dir = thigh / .407;
			rest = vec2(-.99763,-.06880);
		} else {
			pivot = vec3(side*.095,.500,-.022);
			dest = vec3(.5*(hips.x+ankle.x)+side*.005, hips.yz + thigh);
			dir = normalize(delta-thigh);
			rest = vec2(-.99491,.10075);
		}
		turn = vec2(dot(rest,dir), rest.x*dir.y-rest.y*dir.x);
	}
	posed = dest + far_pitch(p-pivot,turn);
	normal = far_pitch(n,turn);
}

void far_joint(int joint, vec3 p, vec3 n, float phase, float gait, out vec3 posed, out vec3 normal) {
	bool sitting = gait <= -8.0;
	int activity = int(max(0.0,-gait)) % 8;
	float moving = max(gait, 0.0);
	float sn = sin(phase), cs = cos(phase);
	float support = .22*cs-.976*sn;
	float sway = support*moving;
	float lead = .96*cs+.28*sn;
	float reach = lead*moving;
	float bounce = (.892*(cs*cs-sn*sn)+.906*cs*sn)*moving;
	float settle = moving < 1.0 ? (1.0-moving)*sin(.59*TIME + phase) : 0.0;
	vec3 shift = vec3(.029*sway+.034*settle, -.009-.019*moving-.017*bounce, -.016*moving);
	if (sitting) {
		shift.y = -.428;
		shift.x *= .26;
	}
	if (joint >= 7 && joint < 13) {
		float side = joint >= 10 ? 1.0 : -1.0;
		vec3 hip = vec3(side*.090,.906+side*.0036*sway,.006+side*.008*reach) + shift;
		far_leg(joint,p,n,phase,moving,sitting,hip,activity != 0 ? 1.0 : clamp(2.2*lead,-1.0,1.0),support,posed,normal);
		return;
	}
	// The angles at the hips and shoulders stay small. Apply their linear
	// rotation to both the body and its attachment points, including hair.
	vec3 pelvis = vec3(0.0,.906,.006);
	vec3 ribs = vec3(0.0,1.13,0.0);
	vec3 hips = vec3(0.0,-.088*reach,.040*sway+.049*settle);
	vec3 torso = vec3(sitting ? -.118 : -.024-.05*moving,.112*reach-.05*settle,-.031*sway-.067*settle);
	if (joint >= 1) {
		shift += cross(hips,ribs-pelvis);
	}
	if (joint >= 3 && joint <= 6) {
		bool right = joint >= 5;
		bool forearm = joint == 4 || joint == 6;
		float side = right ? 1.0 : -1.0;
		float wave = -side*reach;
		float upper = sitting ? .31 : -.093-.31*wave;
		float fore = sitting ? .98 : .22-.27*wave+.09*side*sn*moving;
		bool on_strap = right && design == 4 && activity == 0;
		if (design == 5 && !right) {
			upper = -.076-.121*wave;
			fore = -.061-.044*wave+.009*sn*moving;
		} else if (on_strap) {
			upper = .02;
			fore = 1.79;
		} else if (design == 4) {
			fore += .227;
		} else if (design == 14) {
			upper -= .19*moving;
			fore += .62*moving;
		} else if (design == 12 || design == 15) {
			fore += .12;
		} else if (design == 16) {
			upper += .07*wave;
			fore += .06*wave;
		} else if ((right && activity != 0) || activity == 4) {
			float gesture = .5+.5*sin(TIME+phase);
			upper = activity == 4 ? .98 : .15+.23*gesture;
			fore = activity == 2 ? .72+1.5*smoothstep(.55,.95,gesture) : .90+.46*gesture;
			if (activity == 4) {
				fore = 2.15;
			}
		}
		vec3 shoulder = vec3(side*.193,1.372,.001);
		vec3 elbow = vec3(side*.254,1.123,.010);
		shift += cross(torso, shoulder-ribs);
		vec3 pivot = shoulder;
		if (forearm) {
			shift += shoulder + pitch(elbow-shoulder,upper) - elbow;
			pivot = elbow;
		}
		float angle = forearm ? fore : upper;
		vec2 turn = vec2(cos(angle), sin(angle));
		posed = far_pitch(p-pivot,turn);
		normal = far_pitch(n,turn);
		if (on_strap && forearm) {
			posed.xz = mat2(vec2(.8,-.6),vec2(.6,.8))*posed.xz;
			normal.xz = mat2(vec2(.8,-.6),vec2(.6,.8))*normal.xz;
		}
		posed += pivot+shift;
		return;
	}
	vec3 pivot = joint == 0 ? pelvis : ribs;
	vec3 spin = joint == 0 ? hips : torso;
	if (joint == 2) {
		pivot = vec3(0.0,1.471,-.013);
		shift += cross(torso, pivot-ribs);
		spin = vec3(-.022-.015*bounce, .022*reach+.105*settle, -.014*settle);
		if (activity == 5) {
			spin.x = -.3;
		}
	}
	posed = p + shift + cross(spin,p-pivot);
	normal = n + cross(spin,n);
}

void pose_joint(int joint, int row, vec3 p, vec3 n, vec4 motion, out vec3 posed, out vec3 normal) {
	if (distant) {
		far_joint(joint,p,n,motion.z,motion.w,posed,normal);
	} else {
		vec4 q = texelFetch(joint_poses, ivec2(joint*2,row), 0);
		vec3 shift = texelFetch(joint_poses, ivec2(joint*2+1,row), 0).xyz;
		// Uncurl the fingertips as Lea raises her forearm, leaving the
		// thumb pad, wrist and cuff attached. Reuse the forearm rotation.
		if (design == 6 && joint == 6 && p.y < .817) {
			float raised = smoothstep(.44,.94,turn_quat(q,vec3(0,-1,0)).y);
			float spread = raised * smoothstep(.0,.063,.817-p.y);
			p.x += .020*spread;
			p.z += .30*(p.z+.027)*spread;
		}
		posed = turn_quat(q,p) + shift;
		normal = turn_quat(q,n);
	}
}

void pose_walker(inout vec3 p, inout vec3 n, vec2 weights, vec4 motion, int profile) {
	float packed = weights.x*16.0;
	int first = int(floor(packed));
	int second = int(floor(weights.y*16.0));
	float blend = clamp((fract(packed)-.12)/.46,0.0,1.0);
	if ((first == 2 || second == 2) && p.y > 1.443 && (profile == 7 ? vary_head : profile != 0)) {
		vec3 character = vec3(0.);
		if (profile == 7) character = 2.0*fract((motion.x+.5)*vec3(.618034,.278125,.413731))-1.0;
		else if (profile == 1) character = vec3(.84,-.13,.77);
		else if (profile == 2) character = vec3(-.69,.55,-.51);
		else if (profile == 3) character = vec3(.46,-.57,-.62);
		else if (profile == 4) character = vec3(-.24,.79,.69);
		else if (profile == 5) character = vec3(.84,.24,-.98);
		float jaw = 1.0 - smoothstep(1.475,1.584,p.y);
		vec3 scale = vec3(1.0 + .072*character.x + .112*jaw*character.z,
			1.0 + .061*character.y, 1.0 + .048*character.z);
		p = (p-vec3(0,1.443,-.014))*scale + vec3(0,1.443,-.014);
		n = normalize(n/scale);
	}
	vec3 point_a, normal_a;
	pose_joint(first,int(motion.y+.5),p,n,motion,point_a,normal_a);
	if (first != second && blend > .001) {
		vec3 point_b, normal_b;
		pose_joint(second,int(motion.y+.5),p,n,motion,point_b,normal_b);
		point_a = mix(point_a,point_b,blend);
		normal_a = normalize(mix(normal_a,normal_b,blend));
	}
	p = point_a;
	n = normal_a;
}

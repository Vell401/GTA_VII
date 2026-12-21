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
		vec3 hips, out vec3 posed, out vec3 normal) {
	bool right = joint >= 10;
	int part = right ? joint-10 : joint-7;
	float side = right ? 1.0 : -1.0;
	float t = fract(phase/TAU + (right ? .5 : 0.0));
	float swing = clamp((t-.62)/.38, 0.0, 1.0);
	float arc = 4.0*swing*(1.0-swing);
	float travel = t < .62 ? 1.16*t-.3596 : .3596-.7192*smoothstep(0.0,1.0,swing);
	float roll = .25*(1.0-smoothstep(0.0,.1426,t)) - .53*smoothstep(.4154,.62,t)
			+ .78*smoothstep(0.0,.88,swing);
	roll *= moving;
	vec2 turn = vec2(cos(roll), sin(roll));
	float contact = roll > 0.0 ? .09 : -.17;
	vec3 ankle = vec3(side*(.115-.034*moving), .105+.077*arc*moving,
			.018 + travel*moving + side*.056*(1.0-moving) - (sitting ? .365 : 0.0));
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
	float sway = (.22*cs-.976*sn)*moving;
	float reach = (.96*cs+.28*sn)*moving;
	float bounce = (.958*(cs*cs-sn*sn)+.572*cs*sn)*moving;
	float settle = moving < 1.0 ? (1.0-moving)*sin(.59*TIME + phase) : 0.0;
	vec3 shift = vec3(.028*sway+.034*settle, -.009-.016*moving-.019*bounce, 0.0);
	if (sitting) {
		shift.y = -.428;
		shift.x *= .26;
	}
	if (joint >= 7 && joint < 13) {
		float side = joint >= 10 ? 1.0 : -1.0;
		vec3 hip = vec3(side*.090,.906+side*.0036*sway,.006+side*.008*reach) + shift;
		far_leg(joint,p,n,phase,moving,sitting,hip,posed,normal);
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
			upper = -.05-.097*wave;
			fore = -.035-.068*wave;
		} else if (on_strap) {
			upper = .02;
			fore = 1.79;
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

void pose_walker(inout vec3 p, inout vec3 n, vec2 weights, vec4 motion) {
	float packed = weights.x*16.0;
	int first = int(floor(packed));
	int second = int(floor(weights.y*16.0));
	float blend = clamp((fract(packed)-.12)/.46,0.0,1.0);
	if (vary_head && (first == 2 || second == 2) && p.y > 1.443) {
		vec3 character = 2.0*fract((motion.x+.5)*vec3(.618034,.278125,.413731))-1.0;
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

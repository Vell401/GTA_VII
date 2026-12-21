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

void far_joint(int joint, vec3 p, vec3 n, float phase, float gait, out vec3 posed, out vec3 normal) {
	bool sitting = gait <= -8.0;
	int activity = int(max(0.0,-gait)) % 8;
	float moving = max(gait, 0.0);
	float bob = -.012*cos(2.0*phase)*moving - (sitting ? .424 : 0.0);
	vec3 pivot = vec3(0.0, .906, .006);
	vec3 shift = vec3(.014*sin(phase)*moving, bob, 0.0);
	float angle = 0.0;
	if (joint >= 7 && joint < 13) {
		bool right = joint >= 10;
		int part = right ? joint-10 : joint-7;
		float side = right ? 1.0 : -1.0;
		float cycle = fract(phase/TAU + (right ? .5 : 0.0));
		float wave = cos(TAU*(cycle+.04))*moving;
		float lift = max(0.0, sin(PI*clamp((cycle-.62)/.38,0.0,1.0)))*moving;
		float thigh = sitting ? 1.46 : .47*wave + .14*moving + .24*lift;
		float shin = sitting ? -.04 : .47*wave - .09*moving - .47*lift;
		vec3 hip = vec3(side*.090,.906,.006);
		vec3 knee = vec3(side*.095,.500,-.022);
		vec3 ankle = vec3(side*.090,.105,.018);
		pivot = hip;
		angle = thigh;
		if (part > 0) {
			shift += hip + pitch(knee-hip,thigh) - knee;
			pivot = knee;
			angle = shin;
		}
		if (part == 2) {
			shift += knee + pitch(ankle-knee,shin) - ankle;
			pivot = ankle;
			angle = .12*wave;
		}
	} else if (joint >= 3 && joint <= 6) {
		bool right = joint >= 5;
		bool forearm = joint == 4 || joint == 6;
		float side = right ? 1.0 : -1.0;
		float wave = cos(phase+.25) * moving * (right ? -1.0 : 1.0);
		vec3 shoulder = vec3(side*.193,1.372,.001);
		vec3 elbow = vec3(side*.254,1.123,.010);
		float upper = sitting ? .31 : -.38*wave - .075;
		float fore = sitting ? .98 : -.36*wave + .24;
		if ((right && activity != 0) || activity == 4) {
			float gesture = .5+.5*sin(phase*.24);
			upper = activity == 4 ? .98 : .27+.25*gesture;
			fore = activity == 2 ? .72+1.5*smoothstep(.55,.95,gesture) : .90+.46*gesture;
			if (activity == 4) {
				fore = 2.15;
			}
		}
		pivot = shoulder;
		angle = upper;
		if (forearm) {
			shift += shoulder + pitch(elbow-shoulder,upper) - elbow;
			pivot = elbow;
			angle = fore;
		}
	}
	posed = pivot + pitch(p-pivot, angle) + shift;
	normal = pitch(n, angle);
}

void pose_joint(int joint, int row, vec3 p, vec3 n, vec4 motion, out vec3 posed, out vec3 normal) {
	if (distant) {
		far_joint(joint,p,n,motion.z,motion.w,posed,normal);
	} else {
		vec4 q = texelFetch(joint_poses, ivec2(joint*2,row), 0);
		vec3 shift = texelFetch(joint_poses, ivec2(joint*2+1,row), 0).xyz;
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

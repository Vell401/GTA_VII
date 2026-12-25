shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/life/walker_rig.gdshaderinc"
global uniform float city_twilight;
uniform sampler2D strand_detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 lock_uv;

void vertex() {
	rest_point = VERTEX;
	surface = int(floor(UV.x*32.));
	identity = INSTANCE_CUSTOM.x;
	pigment = texelFetch(wardrobe,ivec2(surface,int(identity+.5)),0).rgb * (OUTPUT_IS_SRGB ? sqrt(UV.y) : UV.y);
	lock_uv = clamp((fract(UV2*16.)-.02)/.96, vec2(0), vec2(1));
	pose_walker(VERTEX,NORMAL,UV2,INSTANCE_CUSTOM);
	// The hair GLB is skinned in this shader. Rebuild a stable orthogonal
	// frame after skinning instead of using the garment palette UV as a tangent.
	if (design >= 4) {
		int row = int(INSTANCE_CUSTOM.y+.5);
		vec4 head = texelFetch(joint_poses, ivec2(4,row),0);
		TANGENT = turn_quat(head,TANGENT);
		TANGENT = normalize(TANGENT-NORMAL*dot(NORMAL,TANGENT));
		if (design == 7 && (surface == 7 || surface == 27) && rest_point.y < 1.63 && rest_point.z < -.042) {
			vec2 swing = vec2(texelFetch(joint_poses,ivec2(3,row),0).a,
					texelFetch(joint_poses,ivec2(5,row),0).a) - 1.;
			float tip = 1.-smoothstep(1.47,1.63,rest_point.y);
			VERTEX.xz += swing*tip*tip;
		}
	} else {
		vec3 reference = abs(NORMAL.y) > .94 ? vec3(1,0,0) : vec3(0,1,0);
		TANGENT = normalize(cross(NORMAL,reference));
	}
	BINORMAL = cross(NORMAL,TANGENT);
}

void fragment() {
	vec3 p = rest_point;
	bool hair = surface == 7 || surface == 26 || surface == 27;
	vec3 hue = pigment;
	float satin = 0.;
	vec3 bounce = vec3(0);
	if (hair) {
		bool scalp = surface == 26;
		vec2 uv = lock_uv * (scalp ? vec2(5.4,1.4) : vec2(.43,1.));
		if (surface == 27) {
			// Break up the silhouette in the same opaque hair draw.
			float lane = mod(float(design),4.);
			uv = vec2((lane+.018+.964*lock_uv.x)*.25,.012+.976*lock_uv.y);
		}
		vec4 fibres = texture(strand_detail,uv);
		if (surface == 27) {
			float threshold = .53-.14*smoothstep(.7,3.2,-VERTEX.z);
			if (fibres.a < threshold) discard;
			hue *= .82+.21*fibres.a;
		}
		vec3 sample_lock = fibres.rgb-vec3(.5);
		// The elongated reflection runs across the fibres. Named cuts
		// carry a continuous strand axis across the bends and UV seams.
		vec3 across = BINORMAL;
		if (design < 4) {
			across = dFdx(VERTEX)*dFdy(uv.y) - dFdy(VERTEX)*dFdx(uv.y);
			float handed = dFdx(uv.x)*dFdy(uv.y) - dFdy(uv.x)*dFdx(uv.y);
			across *= sign(handed)*inversesqrt(max(dot(across,across),1e-20));
		}
		vec2 flow = vec2(dot(across,TANGENT), dot(across,BINORMAL));
		ANISOTROPY_FLOW = dot(flow,flow) > .1 ? normalize(flow) : vec2(0,1);
		ANISOTROPY = .58;
		float close = 1.-smoothstep(.75,4.2,-VERTEX.z);
		vec3 strand = normalize(NORMAL + across * (sample_lock.g*.60*close));
		NORMAL = strand;
		satin = sample_lock.b;
		float grain = 1.+(2.12*sample_lock.r + .64*sample_lock.b)*(OUTPUT_IS_SRGB ? .62 : 1.);
		float root = smoothstep(.0,.32,lock_uv.y);
		hue *= max(.19,grain)*(.78+.27*root);
		if (scalp) {
			float front = (1.-smoothstep(-.08,.015,p.z))*smoothstep(1.598,1.644,p.y);
			float edge = lock_uv.y + sample_lock.r*.075;
			float fade = 1.-smoothstep(.015,.102,edge);
			vec3 complexion = texelFetch(wardrobe,ivec2(0,int(identity+.5)),0).rgb;
			hue = mix(hue,complexion*.66,front*fade*.75);
		}
		// A soft strip of reflected skylight, broken by the roughness map.
		vec3 sky = mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
		vec3 band = normalize(VIEW+.82*sky);
		float alignment = dot(cross(strand,across),band);
		float shine = 1.-smoothstep(.02,.43,abs(alignment+.085+.16*satin));
		float glaze = shine*max(0.,dot(band,strand))*max(0.,.75+1.6*satin);
		// A second, warmer lobe follows the fibre direction around a
		// bend. The same filtered texture breaks up both reflections.
		float glow = 1.-smoothstep(.025,.25,abs(alignment-.19-.21*sample_lock.g));
		glow *= close*max(0.,dot(band,strand))*(.5+sample_lock.r);
		bounce = (vec3(.018,.014,.013)+hue*.26)*glaze;
		bounce += (vec3(.023,.011,.004)+hue*.44)*glow;
		bounce *= 1.-.84*city_twilight;
	} else if (design == 4 && surface == 21 && p.z < -.120) {
		// Inset harbour insignia: two rising waves below the breakwater.
		vec2 q = vec2(p.x/.017,(p.y-1.657)/.011);
		vec2 aa = fwidth(q)*.65;
		float y = q.y + .17*sin(4.5*q.x);
		float mark = 1.-smoothstep(.085,.085+aa.y,abs(abs(y+.16)-.24));
		mark *= 1.-smoothstep(.63,.63+aa.x,abs(q.x));
		hue = mix(vec3(.019,.046,.069),vec3(.96,.81,.47),mark);
	} else if (surface == 19) {
		float band = 1.-smoothstep(.002,.003+fwidth(p.y),abs(p.y-1.648));
		hue *= 1.-.4*band*smoothstep(.065,.092,abs(p.x));
	}
	ALBEDO = hue;
	ROUGHNESS = surface == 23 ? .28 : (hair ? .55-.24*satin : .41);
	METALLIC = surface == 23 ? .72 : 0.;
	SPECULAR = hair ? .21+.17*satin : .43;
	RIM = hair ? .145 : 0.;
	RIM_TINT = .81;
	EMISSION = bounce+hue*city_twilight*.024*float(hair)*vec3(.88,.96,1.08);
}

shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D colour_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_map : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 repeat_per_metre = vec2(0.5);
uniform vec4 stain : source_color = vec4(1.0);
uniform vec3 origin;
uniform float brightness = 1.0;
uniform float relief = 0.6;
uniform vec2 finish = vec2(0.25, 0.8);
uniform bool plaster = false;
uniform bool industrial = false;
uniform float saturation = 1.0;
varying vec3 point;
varying vec3 world_normal;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 axis = abs(n);
	vec3 t = axis.x > max(axis.y,axis.z) ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	vec3 b = normalize(cross(n,t));
	t = normalize(cross(b,n));
	vec2 metre = vec2(dot(point,t), dot(point,b));
	vec2 uv = metre * repeat_per_metre;
	vec2 footprint = fwidth(metre);
	float detail = 1.0 - smoothstep(0.025, 0.22, max(footprint.x, footprint.y));
	vec3 sample_colour = texture(colour_map, uv).rgb;
	float variation = dot(sample_colour, vec3(0.24,0.65,0.11));
	vec3 body = sample_colour * stain.rgb * brightness;
	body = mix(vec3(dot(body,vec3(0.26,0.62,0.12))),body,saturation);
	if (plaster) {
		float limewash = clamp(sqrt(variation)*1.45,0.42,1.3);
		vec2 cloud = point.xy*0.095 + point.z*vec2(0.064,0.076);
		float sponge = dot(texture(colour_map,cloud).rgb,vec3(0.31,0.55,0.14));
		float foot = 1.0 - smoothstep(0.12,0.65+(sponge-0.18)*0.46,point.y);
		body = stain.rgb * (0.50+limewash*0.53+sponge*0.18) * (1.0-0.10*foot);
	}
	if (industrial) {
		float fines = clamp(sqrt(variation),0.07,0.70);
		float cloud = texture(colour_map,metre*0.072).g;
		body = stain.rgb * (0.50+fines*0.27+clamp(cloud,0.0,0.4)*0.20);
		vec2 grid = metre/vec2(3.35,3.8);
		vec2 seams = abs(fract(grid-0.5)-0.5)*vec2(3.35,3.8);
		float spread = 0.5 * length(footprint);
		float gap = 1.0 - smoothstep(0.004, 0.013 + spread, min(seams.x, seams.y));
		body *= 1.0 - 0.42 * gap * (0.017 / (0.017 + spread));
	}
	vec2 relief_xy = texture(relief_map,uv).rg*2.0-1.0;
	vec3 perturbed = n + (t * relief_xy.x + b * relief_xy.y) * (relief * detail);
	NORMAL = normalize((VIEW_MATRIX * vec4(perturbed,0.)).xyz);
	ALBEDO = body;
	ROUGHNESS = mix(finish.x,finish.y, texture(rough_map,uv).r);
	SPECULAR = 0.46;
}

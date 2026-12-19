shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D finish_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform float frequency = 0.62;
uniform bool joints = false;
varying vec3 world_p;
varying vec3 world_n;
void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 axis = abs(normalize(world_n));
	vec2 uv = axis.y > max(axis.x,axis.z) ? world_p.xz : (axis.x > axis.z ? world_p.zy : world_p.xy);
	float grain = dot(texture(finish_map, uv*frequency).rgb,vec3(0.30,0.55,0.15));
	vec3 base = tint*(0.78+0.29*smoothstep(0.035,0.63,grain));
	if (joints && axis.y>0.85) {
		vec2 stones = uv/vec2(1.13,0.74);
		// The stagger is a discontinuity. Measure the footprint before shifting rows.
		float footprint = length(fwidth(stones));
		stones.x += mod(floor(stones.y),2.0)*0.45;
		vec2 line = abs(fract(stones + 0.5) - 0.5);
		float seam = 1.0 - smoothstep(0.005, 0.015 + footprint * 0.5, min(line.x, line.y));
		seam *= 0.020 / (0.020 + footprint * 0.5);
		float tone = fract(sin(dot(mod(floor(stones),vec2(43.,37.)),vec2(12.37,8.35)))*421.16);
		float detail = 1.0 - smoothstep(0.15, 0.70, footprint);
		base *= mix(0.95, (0.91 + 0.08 * tone) * (1.0 - 0.18 * seam), detail);
	}
	ALBEDO = base;
	ROUGHNESS = 0.85;
	SPECULAR = 0.22;
}

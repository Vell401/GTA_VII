shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D survey : filter_nearest, repeat_disable;
uniform sampler2D finish_map : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool textured = false;
uniform float normal_strength = 0.28;
varying float metal;

vec4 control(int address) {
	return texelFetch(survey, ivec2(address % 1024, address / 1024), 0);
}

void vertex() {
	int base = int(round(INSTANCE_CUSTOM.x)) + 1024 * int(round(INSTANCE_CUSTOM.y));
	int corner = base + int(round(UV2.x));
	int side = UV2.y < 0.0 ? -1 : 1;
	vec4 a = control(corner);
	vec4 ab = control(corner + side) - a;
	vec4 ac = control(corner + side * int(round(INSTANCE_CUSTOM.z))) - a;
	vec4 grade = a + ab * VERTEX.x + ac * VERTEX.z;
	float rise = VERTEX.y;
	VERTEX = grade.xyz + vec3(0.0, rise, 0.0);
	if (rise < -8.0) {
		VERTEX.y = grade.a - 0.18;
	}
	vec3 x = float(side) * ab.xyz / max(length(ab.xz), 0.0001);
	vec3 z = float(side) * ac.xyz / max(length(ac.xz), 0.0001);
	mat3 axes = mat3(x, vec3(0.0, 1.0, 0.0), z);
	mat3 cofactor = mat3(cross(axes[1], z), cross(z, x), cross(x, axes[1]));
	NORMAL = normalize(cofactor * NORMAL);
	TANGENT = normalize(axes * TANGENT);
	BINORMAL = normalize(axes * BINORMAL);
	metal = abs(UV2.y) - 1.0;
}

void fragment() {
	vec3 srgb = COLOR.rgb;
	ALBEDO = OUTPUT_IS_SRGB ? srgb : mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), srgb));
	ROUGHNESS = COLOR.a;
	METALLIC = metal;
	if (textured) {
		ALBEDO *= texture(finish_map, UV).rgb;
		NORMAL_MAP = texture(relief_map, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}

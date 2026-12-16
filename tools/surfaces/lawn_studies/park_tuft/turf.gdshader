shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/site_noise.gdshaderinc"
#include "res://shaders/lawn_wear.gdshaderinc"

#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
global uniform float city_twilight;
varying vec3 sunlight_response;
#endif

uniform bool raised_blades = false;
uniform float blade_detail_range = 0.0;
uniform sampler2D bed_detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 sward_dark : source_color;
uniform vec4 sward_light : source_color;
uniform vec4 soil_dark : source_color;
uniform vec4 soil_light : source_color;
uniform vec4 leaf_root : source_color;
uniform vec4 leaf_sage : source_color;
uniform vec4 leaf_olive : source_color;

varying vec3 world_p;
varying vec3 light_normal;
varying flat float side;
varying flat float tuft_tone;

void vertex() {
	if (raised_blades && blade_detail_range > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float distance_to_root = distance(CAMERA_POSITION_WORLD, root);
		float detail = 1.0 - smoothstep(blade_detail_range - 3.0, blade_detail_range, distance_to_root);
		vec3 buried_root = root - normalize(MODEL_MATRIX[1].xyz) * 0.006;
		VERTEX = mix(buried_root, VERTEX, detail);
	}
	world_p = VERTEX;
	light_normal = NORMAL;
	side = NORMAL.y <= 0.025 ? 1.0 : 0.0;
	tuft_tone = INSTANCE_CUSTOM.x;
}

float growth_field(vec2 p) {
	float bed = site_noise(p * 0.23 + vec2(3.92, -9.60));
	vec2 swale = vec2(p.x + 0.30 * p.y, p.y - 0.24 * p.x);
	float drift = site_noise(swale * vec2(0.58, 0.94) + vec2(-5.4, 2.8));
	return smoothstep(0.12, 0.89, bed * 0.67 + drift * 0.33);
}

void fragment() {
	vec2 p = world_p.xz;
	float pixel_size = max(length(dFdx(p)), length(dFdy(p)));
	float growth = growth_field(p);
	vec3 sward = mix(sward_dark.rgb, sward_light.rgb, growth);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	float surface_detail = 1.0;
	float turf_cover = raised_blades || side < 0.5 ? 1.0 : 0.0;
#endif
	if (raised_blades) {
		float range = distance(CAMERA_POSITION_WORLD, world_p);
		float softness = smoothstep(1.7, 4.5, range);
		float distant = smoothstep(5.5, 13.5, range);
		float upright = UV2.y;
		float age = 0.59 * UV2.x + 0.41 * tuft_tone;
		float crown = smoothstep(0.10, 0.88, UV.x);
		float fold = (1.0 - abs(UV.y)) * (1.0 - smoothstep(0.006, 0.020, pixel_size));
		vec3 leaf = mix(leaf_sage.rgb, leaf_olive.rgb, age * 0.74 + (1.0 - growth) * 0.26);
		leaf *= 0.92 + 0.16 * growth + 0.045 * fold;
		vec3 blade = mix(leaf_root.rgb, leaf, 0.17 + 0.83 * crown);
		float shape = mix(0.70, 1.0, upright) * (1.0 - softness * mix(0.55, 0.24, upright));
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		shape *= 1.0 - distant * mix(0.75, 0.90, city_twilight);
		float blade_detail = (crown - 0.62) * mix(0.48, 1.0, upright);
		surface_detail += 0.62 * blade_detail * (1.0 - smoothstep(13.5, 23.0, range));
#else
		shape *= 1.0 - distant * 0.90;
#endif
		ALBEDO = mix(sward * 1.12, blade, shape);
		NORMAL = normalize(mat3(VIEW_MATRIX) * mix(vec3(0.0, 1.0, 0.0), light_normal, shape));
		AO = mix(0.95, mix(0.82, 1.0, crown), shape);
	} else if (side > 0.5) {
		vec2 edge_uv = vec2(world_p.x * 0.77 + world_p.z, world_p.y);
		float grain = site_noise(edge_uv * vec2(42.0, 50.0));
		grain = mix(grain, 0.5, smoothstep(0.012, 0.040, pixel_size));
		ALBEDO = mix(soil_dark.rgb, soil_light.rgb, 0.23 + grain * 0.49);
		AO = 0.92;
	} else {
		vec4 detail = texture(bed_detail, p / 0.72);
		float near_detail = 1.0 - smoothstep(0.012, 0.048, pixel_size);
		float worn = worn_lawn_amount(UV);
		vec2 slip = (detail.ba * 2.0 - 1.0) * (0.28 * near_detail * (1.0 - worn));
		NORMAL = normalize(mat3(VIEW_MATRIX) * (light_normal + vec3(slip.x, 0.0, slip.y)));
		ALBEDO = sward * (1.0 + (detail.r - 0.45) * 0.47 * near_detail);
		ALBEDO = worn_lawn_color(ALBEDO, worn, p, OUTPUT_IS_SRGB);
		AO = 0.89 + 0.15 * detail.r;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
		turf_cover = 1.0 - worn;
		surface_detail += 0.35 * (detail.r - 0.48) * near_detail;
#endif
	}
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	float daylight = (1.0 - city_twilight) * turf_cover;
	vec3 sunlit_turf = mix(vec3(1.28, 1.57, 1.74), vec3(1.61, 1.88, 2.23), growth);
	vec3 shade_tint = mix(vec3(1.0), vec3(0.85, 0.95, 0.85), daylight);
	sunlight_response = mix(vec3(1.0), sunlit_turf * surface_detail, daylight) / shade_tint;
	ALBEDO *= shade_tint;
#endif
	AO_LIGHT_AFFECT = 0.13;
	ROUGHNESS = 0.93;
	SPECULAR = 0.10;
}

#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
float grazing_weight(float cosine) {
	float t = 1.0 - clamp(cosine, 0.0, 1.0);
	float t2 = t * t;
	return t2 * t2 * t;
}

void light() {
	float incidence = max(dot(NORMAL, LIGHT), 0.0);
	float half_angle = max(dot(LIGHT, normalize(LIGHT + VIEW)), 0.0);
	float grazing = 2.0 * ROUGHNESS * half_angle * half_angle - 0.5;
	float diffuse = incidence * (1.0 + grazing * grazing_weight(incidence));
	diffuse *= 1.0 + grazing * grazing_weight(dot(NORMAL, VIEW));
	vec3 incident_light = LIGHT_COLOR;
	if (LIGHT_IS_DIRECTIONAL) {
		// Match the sunlit turf to the courtyard reference while retaining the sky and shadows.
		incident_light *= sunlight_response;
	}
	DIFFUSE_LIGHT += incident_light * (ATTENUATION * diffuse / PI);
}
#endif

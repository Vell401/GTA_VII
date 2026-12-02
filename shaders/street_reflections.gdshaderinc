#include "res://shaders/coastal_twilight.gdshaderinc"

uniform sampler2D reflected_parcels : filter_nearest, repeat_disable;
uniform sampler2D reflected_buildings : filter_nearest, repeat_disable;
uniform sampler2D reflection_sky : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 reflection_grid;
uniform vec3 reflection_sun;
uniform float reflection_yaw;
uniform bool reflection_map_ready = false;

vec3 street_sky(vec3 ray, float evening) {
	vec2 uv = vec2(fract(atan(ray.x, -ray.z) / TAU + reflection_yaw), acos(clamp(ray.y, 0.0, 1.0)) / PI);
	vec3 hdri = textureLod(reflection_sky, uv, 3.2).rgb;
	float luma = dot(hdri / (hdri + vec3(1.0)), vec3(0.25, 0.62, 0.13));
	float cloud = smoothstep(0.39, 0.83, 1.0 - clamp((hdri.b - hdri.r) / max(hdri.b, 0.01), 0.0, 1.0))
			* smoothstep(0.17, 0.60, luma);
	float height = pow(smoothstep(-0.02, 0.8, ray.y), 0.57);
	vec3 day = mix(vec3(0.53, 0.72, 0.88), vec3(0.075, 0.24, 0.54), height);
	day = mix(day, mix(vec3(0.46, 0.53, 0.65), vec3(0.99, 1.03, 1.08), luma), cloud * 0.72);
	return mix(day, twilight_sky(ray, reflection_sun, cloud, luma), evening);
}

bool reflected_block(int id, vec3 origin, vec3 ray, float evening, out vec3 color) {
	ivec2 slot = ivec2(id % 256, (id / 256) * 3);
	vec4 base = texelFetch(reflected_buildings, slot, 0);
	vec3 bounds = texelFetch(reflected_buildings, slot + ivec2(0, 1), 0).xyz;
	mat2 to_local = mat2(vec2(cos(base.w), sin(base.w)), vec2(-sin(base.w), cos(base.w)));
	vec3 start = origin - base.xyz;
	start.xz = to_local * start.xz;
	vec3 dir = ray;
	dir.xz = to_local * ray.xz;
	vec3 inverse_ray = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), dir)) / max(abs(dir), vec3(0.0001));
	vec3 a = (vec3(-bounds.x, 0.0, -bounds.z) - start) * inverse_ray;
	vec3 b = (bounds - start) * inverse_ray;
	vec3 near_t = min(a, b);
	vec3 far_t = max(a, b);
	float t = max(near_t.x, max(near_t.y, near_t.z));
	if (t < 1.4 || t > min(far_t.x, min(far_t.y, far_t.z))) { return false; }
	vec3 hit = start + t * dir;
	vec3 normal = near_t.y >= t ? vec3(0.0, 1.0, 0.0) :
			(near_t.x >= t ? vec3(-sign(dir.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(dir.z)));
	float across = near_t.x >= t ? hit.z : hit.x;
	normal.xz = transpose(to_local) * normal.xz;
	vec3 stone = texelFetch(reflected_buildings, slot + ivec2(0, 2), 0).rgb;
	float sun = max(dot(normal, reflection_sun), 0.0);
	vec2 pane = abs(fract(vec2(across / 3.4, hit.y / 3.65)) - 0.5);
	float windows = (1.0 - smoothstep(0.31, 0.44, pane.x)) * (1.0 - smoothstep(0.28, 0.40, pane.y));
	windows *= (1.0 - abs(normal.y)) * (1.0 - smoothstep(95.0, 235.0, t));
	vec3 day = mix(stone * (0.50 + 0.88 * sun), vec3(0.10, 0.17, 0.22) * (0.85 + 0.48 * sun), windows);
	float lit = step(0.78, fract(sin(dot(floor(vec2(across / 3.4, hit.y / 3.65)), vec2(16.1, 21.3))) * 157.2));
	vec3 night = stone * vec3(0.066, 0.080, 0.12) + vec3(0.42, 0.24, 0.105) * lit * windows;
	color = mix(day, night, evening);
	return true;
}

vec3 street_glass_reflection(vec3 origin, vec3 ray, float evening, float street_detail) {
	vec3 sky = street_sky(ray, evening);
	float ground = 1.0 - smoothstep(-0.20, 0.02, ray.y);
	vec3 color = mix(sky, mix(vec3(0.15, 0.155, 0.14), vec3(0.018, 0.023, 0.030), evening), ground);
	if (street_detail > 0.001) {
		ivec2 map_size = textureSize(reflected_parcels, 0);
		int previous = 0;
		float distance_along = 4.0;
		for (int i = 0; i < 11; i++) {
			ivec2 cell = ivec2(floor((origin.xz + ray.xz * distance_along - reflection_grid.xy) / reflection_grid.z));
			if (any(lessThan(cell, ivec2(0))) || any(greaterThanEqual(cell, map_size))) { break; }
			ivec2 bytes = ivec2(texelFetch(reflected_parcels, cell, 0).rg * 255.0 + 0.5);
			int id = bytes.x + bytes.y * 256;
			if (id != 0 && id != previous) {
				vec3 wall;
				if (reflected_block(id, origin, ray, evening, wall)) {
					color = mix(color, wall, street_detail);
					break;
				}
			}
			previous = id;
			distance_along = distance_along * 1.36 + 3.0;
		}
	}
	return color;
}

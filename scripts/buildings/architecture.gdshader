shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/street_reflections.gdshaderinc"

global uniform float city_twilight;
uniform sampler2D plaster_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_position;
varying vec3 local_position;
varying flat vec2 building_origin;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_position = VERTEX;
	building_origin = MODEL_MATRIX[3].xz;
}

float noise_at(vec3 cell) {
	return fract(sin(dot(mod(cell, 257.0), vec3(41.37, 73.11, 17.31))) * 4375.51);
}

// Intersect the ray behind a pane with a shallow room. The view moves across
// the ceiling, returns and back wall as the observer walks past.
vec3 room_color(vec2 pane, vec3 eye, vec3 normal, vec3 tint, float tenant, float finish) {
	vec3 right = normalize(cross(normal, vec3(0.0, 1.0, 0.0)));
	vec2 drift = -vec2(dot(eye, right), eye.y) / max(dot(normal, eye), 0.08);
	vec2 edge = mix(pane, 1.0 - pane, step(vec2(0.0), drift));
	vec2 travel = edge / max(abs(drift), vec2(0.001));
	bool display = finish > 0.57;
	bool entrance = finish > 0.61;
	float back = display ? (entrance ? 0.53 : 0.26) : 0.62;
	float depth = min(back, min(travel.x, travel.y));
	vec2 hit = pane + drift * depth;
	bool at_back = depth >= back - 0.001;
	if (display) {
		vec3 joinery = mix(vec3(0.30, 0.32, 0.30), vec3(0.53, 0.42, 0.26), tenant);
		if (!at_back) {
			float wash = 0.16 * smoothstep(0.26, 0.87, hit.y);
			return joinery * (travel.x < travel.y ? 0.35 + wash : (drift.y > 0.0 ? 1.12 : 0.40));
		}
		if (entrance && abs(hit.x - 0.50) < 0.16) {
			float floor_light = (1.0 - smoothstep(0.14, 0.25, hit.y)) * 0.19;
			float ceiling_light = smoothstep(0.86, 0.89, hit.y) * (1.0 - smoothstep(0.94, 0.98, hit.y));
			float surround = smoothstep(0.10, 0.15, abs(hit.x - 0.50));
			return joinery * (0.19 + floor_light + ceiling_light * 0.68 + surround * 0.38);
		}
		float profile = floor(tenant * 3.0);
		float decks = 2.0 + profile;
		float tier = floor((hit.y - 0.07) * decks);
		float shelf_y = fract((hit.y - 0.07) * decks);
		float shelf = 1.0 - smoothstep(0.020, 0.046, abs(shelf_y - 0.20));
		float shelf_light = exp(-abs(shelf_y - 0.23) * 8.5);
		vec3 display_color = joinery * (0.54 + 0.44 * shelf_light);
		vec2 item = vec2(hit.x * (4.0 + profile * 2.0), tier);
		float model = noise_at(vec3(floor(item), tenant * 67.0));
		float inset = abs(fract(item.x) - 0.5);
		float stagger = 1.0 - smoothstep(0.22 + 0.17 * model, 0.34 + 0.17 * model, inset);
		float pack = stagger * smoothstep(0.22, 0.28, shelf_y) * (1.0 - smoothstep(0.58 + 0.25 * model, 0.65 + 0.25 * model, shelf_y));
		vec3 product = mix(vec3(0.41, 0.20, 0.095), vec3(0.78, 0.61, 0.31), model);
		if (profile == 1.0) {
			product = mix(vec3(0.20, 0.28, 0.26), vec3(0.62, 0.41, 0.27), model);
		} else if (profile == 2.0) {
			product = mix(vec3(0.13, 0.27, 0.31), vec3(0.54, 0.23, 0.19), model);
		}
		float rack = smoothstep(0.10, 0.15, hit.y) * (1.0 - smoothstep(0.86, 0.94, hit.y));
		return mix(display_color, mix(mix(display_color, product * 0.72, pack), joinery * 0.35, shelf), rack);
	}
	vec3 upholstery = mix(vec3(0.18, 0.23, 0.25), vec3(0.40, 0.29, 0.17), tenant);
	vec3 wall = upholstery * (0.50 + 0.40 * hit.y);
	if (!at_back) {
		wall = upholstery * (travel.x < travel.y ? 0.57 : (drift.y > 0.0 ? 1.06 : 0.42));
	} else {
		// Dark cabinet against the back wall and a single framed picture.
		wall *= mix(0.46, 1.0, smoothstep(0.26, 0.29, hit.y));
		vec2 art = abs(hit - vec2(0.30 + tenant * 0.38, 0.63));
		wall *= mix(1.0, 1.62, (1.0 - smoothstep(0.14, 0.16, art.x)) * (1.0 - smoothstep(0.09, 0.11, art.y)));
	}
	float blind = smoothstep(0.987 - 0.52 * tenant * tenant, 1.0 - 0.52 * tenant * tenant, pane.y);
	float slats = 0.82 + 0.18 * cos(pane.y * 150.0) * (1.0 - smoothstep(0.016, 0.045, fwidth(pane.y)));
	return mix(wall * mix(vec3(0.65), tint, 0.35), vec3(0.38, 0.37, 0.32) * slats, blind);
}

void fragment() {
	vec3 color = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
	vec3 base = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	float glass = step(0.35, COLOR.a) * (1.0 - step(0.65, COLOR.a));
	float metal = 1.0 - step(0.35, COLOR.a);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	float grain_fade = 1.0 - smoothstep(0.012, 0.11, length(fwidth(world_position)));
	float grain = noise_at(floor(local_position * 36.0)) - 0.5;
	float stone_tone = 1.0 + grain * grain_fade * 0.042 + sin(local_position.y * 3.1 + local_position.x * 0.8) * 0.018;
	float tiled = step(0.74, COLOR.a) * (1.0 - step(0.94, COLOR.a));
	float masonry = 1.0 - step(0.84, COLOR.a);
	vec2 facing_axis = abs(n.x) > abs(n.z) ? vec2(0.0, 1.0) : vec2(1.0, 0.0);
	float course_size = mix(0.22, 0.12, masonry);
	vec2 bond = vec2(dot(world_position.xz, facing_axis) * mix(2.4, 3.2, masonry),
			local_position.y / course_size);
	bond.x += mod(floor(bond.y), 2.0) * 0.5;
	vec2 line = abs(fract(bond) - 0.5);
	float joint = smoothstep(0.43, 0.50, max(line.x, line.y));
	float bond_fade = 1.0 - smoothstep(0.035, 0.105, length(fwidth(world_position)));
	vec2 wall_uv = vec2(dot(world_position.xz, facing_axis), local_position.y) * 0.42;
	float plaster = texture(plaster_map, wall_uv).r;
	vec3 cladding = mix(base * stone_tone * (0.90 + plaster * 0.18), base * (1.0 - joint * 0.24), tiled * bond_fade);
	float roughness = 0.80 + (plaster - 0.44) * 0.10;
	if (COLOR.a > 0.94 && grain_fade > 0.01) {
		vec3 tangent = abs(n.y) < 0.85 ? normalize(cross(n, vec3(0.0, 1.0, 0.0))) : vec3(1.0, 0.0, 0.0);
		vec3 bitangent = normalize(cross(tangent, n));
		vec2 uv = vec2(dot(world_position, tangent), dot(world_position, bitangent)) * 0.42;
		vec2 relief = texture(plaster_normal, uv).xy * 2.0 - 1.0;
		NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n + (tangent * relief.x + bitangent * relief.y) * 0.26 * grain_fade));
	}
	if (tiled > 0.5 && masonry < 0.5) {
		roughness = mix(0.34, 0.82, joint * bond_fade);
	}
	if (tiled * masonry > 0.5 && abs(n.y) < 0.44) {
		vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 up = normalize(cross(n, along));
		vec2 wall = vec2(dot(world_position, along), world_position.y) * 0.29;
		vec3 masonry_tone = texture(brick_map, wall).rgb;
		float brick_light = dot(masonry_tone, vec3(0.29, 0.57, 0.14));
		float tone = mix(0.68, 1.26, smoothstep(0.17, 0.56, brick_light));
		cladding = base * tone * stone_tone;
		vec2 bump = texture(brick_normal, wall).xy * 2.0 - 1.0;
		vec3 relief = normalize(n + (along * bump.x + up * bump.y) * 0.44 * bond_fade);
		NORMAL = normalize(mat3(VIEW_MATRIX) * relief);
	}
	ALBEDO = cladding;
	float arcade = step(0.67, COLOR.a) * (1.0 - step(0.72, COLOR.a));
	EMISSION = base * arcade * 0.14;
	if (UV.y < -0.75 && city_twilight > 0.0) {
		vec3 light = UV.y < -1.5 ? vec3(1.70, 1.25, 0.78)
				: pow(color, vec3(2.2)) * vec3(1.0, 0.78, 0.53) * UV.x * 1.36;
		EMISSION += coastal_output(light) * city_twilight;
	}
	if (COLOR.a > 0.72 && COLOR.a < 0.74) {
		// Closed shops have a permanent lining even beyond the shelf mesh range.
		vec3 liner = pow(color, vec3(2.2)) * vec3(1.0, 0.81, 0.63)
				* (0.25 + 0.08 * n.y) * mix(0.64, 1.0, city_twilight);
		EMISSION = OUTPUT_IS_SRGB ? mix(liner * 12.92, 1.055 * pow(liner, vec3(1.0 / 2.4)) - 0.055,
				step(vec3(0.0031308), liner)) : liner;
	}
	METALLIC = metal * 0.69;
	ROUGHNESS = mix(roughness, 0.35, metal);
	SPECULAR = mix(0.29, 0.62, metal);
	if (glass > 0.5) {
		bool display = COLOR.a > 0.57;
		vec3 interior = base * 0.67;
		float tenant = fract(dot(color, vec3(12.37, 19.23, 7.61)));
		if (UV.y > 0.0 && abs(n.y) < 0.82) {
			interior = room_color(UV, eye, n, color, tenant, COLOR.a);
		}
		ALBEDO = (display ? mix(base * 0.38, interior * 0.62, 0.63) : mix(base, interior, 0.60) * 0.57);
		EMISSION = interior * (display ? 0.22 : 0.19) + base * 0.085;
		METALLIC = display ? 0.11 : 0.33;
		ROUGHNESS = display ? 0.20 : 0.17;
		SPECULAR = display ? 0.55 : 0.76;
		if (city_twilight > 0.0) {
			float household = fract(tenant + noise_at(vec3(floor(building_origin * 0.13), 3.0)));
			float room_light = display ? (0.32 + 0.85 * tenant) : step(0.73, household) * (0.37 + household * 0.27);
			vec3 warm = mix(vec3(1.0, 0.66, 0.38), vec3(1.0, 0.91, 0.77), tenant);
			vec3 emission = interior * (vec3(0.16) + warm * room_light);
			if (OUTPUT_IS_SRGB) {
				emission = mix(emission * 12.92, 1.055 * pow(emission, vec3(1.0 / 2.4)) - 0.055,
						step(vec3(0.0031308), emission));
			}
			EMISSION = mix(EMISSION, emission, city_twilight);
		}
		if (reflection_map_ready && !display && abs(n.y) < 0.82) {
			float range_to_pane = distance(CAMERA_POSITION_WORLD, world_position);
			float facing = clamp(dot(eye, n), 0.0, 1.0);
			vec3 reflected = street_glass_reflection(world_position, reflect(-eye, n), city_twilight,
					1.0 - smoothstep(86.0, 138.0, range_to_pane));
			float strength = (0.13 + 0.54 * pow(1.0 - facing, 3.0)) * mix(1.0, 0.76, city_twilight);
			ALBEDO *= 1.0 - strength;
			EMISSION = mix(EMISSION, coastal_output(reflected), strength);
		}
	}
}

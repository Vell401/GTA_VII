shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D plaster_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D plaster_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world_position;
varying vec3 local_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_position = VERTEX;
}

float noise_at(vec3 cell) {
	return fract(sin(dot(mod(cell, 257.0), vec3(41.37, 73.11, 17.31))) * 4375.51);
}

// Intersect the ray behind a pane with a shallow room. The view moves across
// the ceiling, returns and back wall as the observer walks past.
vec3 room_color(vec2 pane, vec3 eye, vec3 normal, vec3 tint, float tenant) {
	vec3 right = normalize(cross(normal, vec3(0.0, 1.0, 0.0)));
	vec2 drift = -vec2(dot(eye, right), eye.y) / max(dot(normal, eye), 0.08);
	vec2 edge = mix(pane, 1.0 - pane, step(vec2(0.0), drift));
	vec2 travel = edge / max(abs(drift), vec2(0.001));
	float depth = min(0.62, min(travel.x, travel.y));
	vec2 hit = pane + drift * depth;
	vec3 upholstery = mix(vec3(0.18, 0.23, 0.25), vec3(0.40, 0.29, 0.17), tenant);
	vec3 wall = upholstery * (0.50 + 0.40 * hit.y);
	if (depth < 0.619) {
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
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float glass = step(0.35, COLOR.a) * (1.0 - step(0.65, COLOR.a));
	float metal = 1.0 - step(0.35, COLOR.a);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	float grain_fade = 1.0 - smoothstep(0.012, 0.11, length(fwidth(world_position)));
	float grain = noise_at(floor(local_position * 36.0)) - 0.5;
	float stone_tone = 1.0 + grain * grain_fade * 0.16 + sin(local_position.y * 3.1 + local_position.x * 0.8) * 0.023;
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
	METALLIC = metal * 0.69;
	ROUGHNESS = mix(roughness, 0.35, metal);
	SPECULAR = mix(0.29, 0.62, metal);
	if (glass > 0.5) {
		vec3 interior = base * 0.67;
		if (UV.y > 0.0 && abs(n.y) < 0.82) {
			float tenant = fract(dot(COLOR.rgb, vec3(12.37, 19.23, 7.61)));
			interior = room_color(UV, eye, n, COLOR.rgb, tenant);
		}
		ALBEDO = mix(base, interior, 0.60) * 0.57;
		EMISSION = interior * 0.19 + base * 0.085;
		METALLIC = 0.33;
		ROUGHNESS = 0.17;
		SPECULAR = 0.76;
	}
}

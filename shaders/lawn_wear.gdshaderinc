uniform float worn_lawn_tile_metres = 0.0;
uniform float worn_lawn_uv_metres = 1.0;
uniform vec4 worn_lawn_tile_bounds;
uniform ivec2 worn_lawn_lookup;
uniform int worn_lawn_max_probes = 0;
uniform sampler2D worn_lawn_index : filter_nearest, repeat_disable;
uniform sampler2D worn_lawn_atlas : filter_linear, repeat_disable;
uniform sampler2D worn_lawn_grain : repeat_enable, filter_linear_mipmap_anisotropic;

float worn_lawn_amount(vec2 local_uv) {
	if (worn_lawn_tile_metres <= 0.0) {
		return 0.0;
	}
	vec2 tile_at = local_uv * worn_lawn_uv_metres / worn_lawn_tile_metres;
	vec2 cell = floor(tile_at);
	if (any(lessThan(cell, worn_lawn_tile_bounds.xy))
			|| any(greaterThan(cell, worn_lawn_tile_bounds.zw))) {
		return 0.0;
	}
	ivec2 key = ivec2(cell);
	uint hash = uint(key.x) * 73856093u ^ uint(key.y) * 19349663u;
	int slot = int(hash & uint(worn_lawn_lookup.y));
	for (int probe = 0; probe < worn_lawn_max_probes; probe++) {
		ivec2 texel = ivec2(slot % worn_lawn_lookup.x, slot / worn_lawn_lookup.x);
		vec4 entry = texelFetch(worn_lawn_index, texel, 0);
		if (entry.z < 0.5) {
			break;
		}
		if (all(equal(entry.xy, cell))) {
			// A 32 texel tile with a one-texel apron on each side.
			vec2 pixel = (entry.zw - vec2(1.0, 0.0)) * 34.0 + 1.0 + fract(tile_at) * 32.0;
			return textureLod(worn_lawn_atlas, pixel / vec2(textureSize(worn_lawn_atlas, 0)), 0.0).r;
		}
		slot = (slot + 1) & worn_lawn_lookup.y;
	}
	return 0.0;
}

float worn_lawn_cell(ivec2 point) {
	uint hash = uint(point.x) * 1597334677u ^ uint(point.y) * 734471279u;
	hash = (hash ^ (hash >> 16u)) * 2146121005u;
	hash = (hash ^ (hash >> 15u)) * 2030781397u;
	return float((hash ^ (hash >> 16u)) & 65535u) / 65535.0;
}

float worn_lawn_noise(vec2 at) {
	ivec2 corner = ivec2(floor(at));
	vec2 f = fract(at);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	return mix(mix(worn_lawn_cell(corner), worn_lawn_cell(corner + ivec2(1, 0)), blend.x),
			mix(worn_lawn_cell(corner + ivec2(0, 1)), worn_lawn_cell(corner + ivec2(1, 1)), blend.x), blend.y);
}

vec3 worn_lawn_color(vec3 original, float wear, vec2 world_xz, bool srgb_output) {
	mat2 soil_axes = mat2(vec2(0.82, -0.57), vec2(0.57, 0.82));
	vec2 axes = soil_axes * world_xz;
	vec2 dx = dFdx(axes);
	vec2 dy = dFdy(axes);
	float pixel = max(length(dx), length(dy));
	if (wear <= 0.0) {
		return original;
	}
	float beds = worn_lawn_noise(axes * vec2(0.64, 0.91) + vec2(37.1, -8.32));
	float scuffs = worn_lawn_noise(axes * vec2(7.7, 5.3) + vec2(-3.64, 1.12));
	scuffs = mix(scuffs, 0.5, smoothstep(0.034, 0.14, pixel));
	// Use a small footprint and the scan's local contrast as packed grit.
	vec2 frequency = vec2(2.22, 2.76);
	vec2 grain_uv = axes * frequency + vec2(0.15 * beds, 0.072 * scuffs);
	float grain = textureGrad(worn_lawn_grain, grain_uv, dx * frequency, dy * frequency).g;
	float washed = textureLod(worn_lawn_grain, grain_uv, 5.6).g;
	float grit = clamp(grain - washed, -0.095, 0.095) * (1.0 - smoothstep(0.011, 0.056, pixel));
	vec3 earth = mix(vec3(0.386, 0.333, 0.263), vec3(0.498, 0.431, 0.344), beds);
	earth += (scuffs - 0.5) * vec3(0.047, 0.040, 0.031);
	earth += grit * vec3(0.89, 0.81, 0.70);
	earth = mix(earth, vec3(0.461, 0.409, 0.326), (1.0 - wear) * scuffs * 0.40);
	vec3 soil = srgb_output ? earth : mix(earth / 12.92, pow((earth + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), earth));
	return mix(original, soil, smoothstep(0.015, 0.89, wear));
}

vec3 worn_lawn_color(vec3 original, vec2 local_uv, vec2 world_xz, bool srgb_output) {
	return worn_lawn_color(original, worn_lawn_amount(local_uv), world_xz, srgb_output);
}

shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;

// The scan supplies a grain mask; the palette supplies the surface colour.
uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float aggregate_metres = 1.0;
uniform float aggregate_amount = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile_metres = 2.0;
uniform float contrast = 1.0;
uniform float scan_mean = 0.39;
uniform float weathering = 0.12;
uniform float roughness = 0.9;
uniform float normal_strength = 0.4;
uniform vec2 slab_metres = vec2(0.0);
uniform vec2 half_joint = vec2(0.01);
uniform float stagger = 0.0;
uniform float slab_variation = 0.07;
uniform bool herringbone = false;

#include "res://shaders/site_noise.gdshaderinc"

varying vec2 metres;

void vertex() {
	vec3 axis = abs(NORMAL.x) > 0.93 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(axis - NORMAL * dot(axis, NORMAL));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
	metres = VERTEX.xz;
	if (abs(NORMAL.y) < 0.1) {
		metres = vec2(dot(VERTEX, TANGENT), dot(VERTEX, BINORMAL));
	}
}

// Area of the pixel footprint covered by the nearest joint, per axis.
vec2 joint_coverage(vec2 distance_m, vec2 half_width, vec2 footprint) {
	return clamp((half_width + 0.5 * footprint - distance_m) / footprint,
			vec2(0.0), min(vec2(1.0), 2.0 * half_width / footprint));
}

// The paving scan repeats seven chevrons across and 22 courses down.
// Group diagonal cells in threes, letting the actual scanned joints show
// through the irregular edges instead of drawing a second set of lines.
float brick_firing(vec2 uv) {
	vec2 grid = vec2(uv.x * 21.0 + uv.y * 22.0, uv.x * 21.0 - uv.y * 22.0)
			- vec2(1.20, 0.726);
	float lane = floor((floor(grid.x) + floor(grid.y)) / 3.0);
	vec2 brick = mod(lane, 2.0) == 0.0 ? grid : grid.yx;
	float row = floor(brick.y);
	vec2 local = vec2(brick.x + row - 3.0 * lane, fract(brick.y));
	vec2 edge = vec2(1.5, 0.5) - abs(local - vec2(1.5, 0.5));
	return (site_cell(vec2(lane, row)) - 0.5) * smoothstep(0.0, 0.16, min(edge.x, edge.y));
}

void fragment() {
	vec2 dx = dFdx(metres);
	vec2 dy = dFdy(metres);
	vec2 footprint = max(abs(dx) + abs(dy), vec2(0.0001));
	float span = max(footprint.x, footprint.y);
	bool masonry = herringbone || slab_metres.x > 0.0;
	float detail = masonry ? 1.0 - smoothstep(0.024, 0.16, span) : 1.0 - smoothstep(0.035, 0.28, span);
	vec2 uv = metres / tile_metres;
	vec2 slope = vec2(0.0);
	float variation = 0.0;
	float seam = 0.0;
	float wear = 0.0;
	if (slab_metres.x > 0.0 && span < 0.65) {
		vec2 course = metres / slab_metres;
		course.x += mod(floor(course.y), 2.0) * stagger;
		vec2 nearest = (fract(course + 0.5) - 0.5) * slab_metres;
		vec2 lines = joint_coverage(abs(nearest), half_joint, footprint);
		// Staggered joints must fade before a pixel straddles several courses.
		float limit = min(0.65, 0.75 * slab_metres.y);
		seam = max(lines.x, lines.y) * (1.0 - smoothstep(0.25 * limit, limit, span));
		if (detail > 0.0) {
			// Cut each slab from a different part of the scan. Use the original
			// world gradients below so filtering never crosses the UV offset.
			float slab = site_cell(floor(course));
			uv += fract(vec2(7.7, 13.1) * slab);
			variation = (slab - 0.5) * detail;
			vec2 shoulder = joint_coverage(abs(nearest), 2.2 * half_joint, footprint) - lines;
			slope = -0.22 * sign(nearest) * shoulder;
			wear = max(shoulder.x, shoulder.y) * detail;
		}
	}

	// Beyond the relief fade keep the mean scan brightness and broad stains.
	float grain = herringbone ? 0.315 : 0.43;
	if (detail > 0.0 || !masonry) {
		vec3 sample_rgb = textureGrad(albedo_map, uv, dx / tile_metres, dy / tile_metres).rgb;
		float luma = dot(sample_rgb, vec3(0.299, 0.587, 0.114));
		grain = masonry ? mix(grain, luma, detail) : luma;
	}
	if (detail > 0.0) {
		vec2 relief = textureGrad(normal_map, uv, dx / tile_metres, dy / tile_metres).rg * 2.0 - 1.0;
		// The slab and clay scans encode +Y towards decreasing V.
		if (masonry) relief.y = -relief.y;
		slope += relief * normal_strength;
		if (herringbone && span < 0.055) {
			float resolved = 1.0 - smoothstep(0.009, 0.055, span);
			seam = (1.0 - smoothstep(0.16, 0.30, grain)) * resolved;
			variation = brick_firing(uv) * resolved * (1.0 - seam);
			wear = min(1.0, dot(relief, relief) * 4.0) * (resolved - seam);
		}
	}
	float age = 0.0;
	if (masonry && span < 1.0) {
		age = (site_noise(metres * 0.31) - 0.5) * (1.0 - smoothstep(0.35, 1.0, span));
	}
	// Centre the aggregate around its own mean. Dark asphalt scans otherwise
	// attenuate the chosen binder colour twice, especially at grazing angles.
	float tone = 1.0 + (grain - scan_mean) * contrast + age * 0.19 + wear * 0.10;
	if (!masonry) tone += (site_noise(metres * 0.13) - 0.5) * weathering;
	if (aggregate_amount > 0.0) {
		vec2 aggregate_uv = metres / aggregate_metres;
		tone += (texture(aggregate_map, aggregate_uv).g - 0.42) * aggregate_amount;
		if (detail > 0.0) {
			slope += (textureGrad(aggregate_normal, aggregate_uv, dx / aggregate_metres,
					dy / aggregate_metres).rg * 2.0 - 1.0) * (0.45 * aggregate_amount);
		}
	}
	tone *= 1.0 - seam * (herringbone ? 0.12 : 0.56);
	vec3 firing = herringbone ? vec3(0.74, 1.14, 1.57) : vec3(1.0, 0.93, 0.83);
	vec3 colour = clamp(vec3(tone) + firing * variation * slab_variation, vec3(0.15), vec3(1.65));
	ALBEDO = tint.rgb * (OUTPUT_IS_SRGB ? pow(colour, vec3(1.0 / 2.2)) : colour);
	ROUGHNESS = clamp(roughness + (scan_mean - grain) * 0.12 + seam * 0.14
			- wear * 0.10 - variation * 0.085 - age * 0.09, 0.64, 0.99);
	NORMAL = normalize(NORMAL + (slope.x * TANGENT + slope.y * BINORMAL) * detail);
	SPECULAR = 0.2;
}

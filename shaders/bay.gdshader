shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/coastal_twilight.gdshaderinc"

global uniform float city_twilight;
uniform sampler2D panorama : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wave_field : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sky_offset = 0.21;
uniform vec3 deep_color : source_color = vec3(0.064, 0.254, 0.394);
uniform vec3 tidal_color : source_color = vec3(0.16, 0.56, 0.54);
uniform vec3 horizon_color = vec3(0.40, 0.61, 0.80);
uniform vec3 sun_vector = vec3(-0.45, 0.62, -0.64);
uniform vec4 moorings[12];
uniform vec4 vessels[4];
varying vec3 world_position;

float hill(float x, float center, float radius) {
	float t = (x - center) / radius;
	return exp(-t * t);
}

float smooth_min(float a, float b, float corner) {
	float t = max(corner - abs(a - b), 0.0) / corner;
	return min(a, b) - t * t * corner * 0.25;
}

// Keep in line with Terrain.coast_distance.
float coast_distance(vec2 p) {
	float x = p.x;
	float z = p.y;
	float n = -1170.0 - 75.0 * sin(x / 340.0) - 65.0 * cos(x / 630.0);
	n += -230.0 * hill(x, -1780.0, 470.0) + 154.0 * hill(x, -1070.0, 245.0);
	n += 142.0 * hill(x, 1660.0, 480.0);
	float w = -2050.0 - 245.0 * hill(z, -600.0, 510.0);
	w += 310.0 * hill(z, 1350.0, 400.0) + 105.0 * sin(z * 0.004);
	float e = 2130.0 + 160.0 * sin((z + 110.0) * 0.003);
	e += -211.0 * hill(z, -400.0, 840.0) + 245.0 * hill(z, 930.0, 650.0);
	float s = 1500.0 + 168.0 * hill(x, 1320.0, 800.0);
	s += -190.0 * hill(x, -1780.0, 470.0) + 60.0 * sin(x * 0.003);
	return smooth_min(smooth_min(z - n, x - w, 110.0),
			smooth_min(e - x, s - z, 110.0), 160.0);
}

// Trace the reflected wave ray up to Paloma Pier's soffit. Pile positions
// follow the constants in Landmarks. Each row needs only its nearest cylinder.
float pier_silhouette(vec2 p, vec3 ray, float pixel_span) {
	vec2 run = ray.xz * (5.0 / max(ray.y, 0.04));
	vec2 hit = p + run;
	vec2 deck = abs(hit - vec2(-60.0, -1243.0)) - vec2(7.9, 190.0);
	vec2 landing = abs(hit - vec2(-60.0, -1447.0)) - vec2(26.0, 19.0);
	float edge = min(max(deck.x, deck.y), max(landing.x, landing.y));
	float dx = run.x < 0.0 ? min(run.x, -0.0001) : max(run.x, 0.0001);
	float run_sq = max(dot(run, run), 0.0001);
	for (int side = -1; side <= 1; side += 2) {
		float row_x = -60.0 + float(side) * 6.25;
		float crossed_z = p.y + run.y * clamp((row_x - p.x) / dx, 0.0, 1.0);
		float pile = clamp(round((crossed_z + 1419.0) / 14.0), 0.0, 25.0);
		vec2 offset = p - vec2(row_x, -1419.0 + pile * 14.0);
		float nearest = clamp(-dot(offset, run) / run_sq, 0.0, 1.0);
		edge = min(edge, length(offset + nearest * run) - 0.525);
	}
	float blur = 0.20 + min(pixel_span, 5.0) * 0.32;
	return (1.0 - smoothstep(-blur, blur, edge)) * smoothstep(0.020, 0.066, ray.y);
}

// Paloma Pier has a pair of lanterns every 24 m. The outward rail is visible
// across the water. Only its three closest reflected sources need evaluating.
float pier_lantern_reflection(vec2 p, vec3 eye, vec3 normal, float pixel_span) {
	const float height = 8.18; // Landmarks.pier_height() + lens height above sea level.
	float rail_x = -60.0 + sign(p.x + 60.0) * 7.32;
	float projected_z = p.y - eye.z * height / max(eye.y, 0.055);
	float lamp = clamp(round((projected_z + 1429.0) / 24.0), 0.0, 15.0);
	float exponent = mix(145.0, 52.0, smoothstep(0.48, 3.8, pixel_span));
	float glint = 0.0;
	for (int neighbor = -1; neighbor <= 1; neighbor++) {
		float row = lamp + float(neighbor);
		if (row < 0.0 || row > 15.0) { continue; }
		vec3 light = vec3(rail_x - p.x, height, -1429.0 + row * 24.0 - p.y);
		float range_sq = dot(light, light);
		vec3 half_vector = normalize(eye + light * inversesqrt(range_sq));
		float fresnel = 0.023 + 0.977 * pow(1.0 - clamp(dot(eye, half_vector), 0.0, 1.0), 5.0);
		float lobe = pow(max(dot(normal, half_vector), 0.0), exponent) * (exponent / 145.0);
		glint += fresnel * lobe * (220.0 / (52.0 + range_sq))
				* (1.0 - smoothstep(6400.0, 14400.0, range_sq));
	}
	return glint * smoothstep(7.7, 12.0, abs(p.x + 60.0));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float distance_to_view = length(CAMERA_POSITION_WORLD - world_position);
	float time = TIME * 0.48;
	float d = coast_distance(p);
	// RG stores slopes and B stores elevation from a tileable wind-wave spectrum.
	vec3 rollers = texture(wave_field, p / 184.0 + vec2(0.002, -0.010) * time).rgb - 0.5;
	mat2 cross_sea = mat2(vec2(0.83, 0.558), vec2(-0.558, 0.83));
	vec3 chop = texture(wave_field, cross_sea * p / 38.0 + rollers.rb * 0.115
			+ vec2(-0.004, -0.024) * time).rgb - 0.5;
	vec2 short_waves = texture(wave_field, p / 8.3 + chop.rg * 0.12
			+ vec2(0.014, -0.054) * time).rg - 0.5;
	float pixel_span = length(fwidth(p));
	float ripple_visibility = 1.0 - smoothstep(0.45, 10.0, pixel_span);
	float swell = rollers.b;
	float shoaling = chop.b;
	vec2 drift = rollers.rg;
	float shallow = smoothstep(-100.0, 10.0, d + swell * 13.0 + chop.b * 4.0);
	vec2 slope = rollers.rg * 0.44 + transpose(cross_sea) * chop.rg * 0.43
			+ short_waves * 0.22;
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
	float facing = clamp(dot(normal, eye), 0.0, 1.0);
	vec3 reflected_ray = reflect(-eye, normal);
	vec2 sky_uv = vec2(fract(atan(reflected_ray.x, -reflected_ray.z) / TAU + sky_offset),
			acos(clamp(reflected_ray.y, 0.0, 1.0)) / PI);
	vec3 sky_light = textureLod(panorama, sky_uv, 3.8).rgb;
	float cloud = smoothstep(0.39, 0.83, 1.0 - clamp((sky_light.b - sky_light.r) / max(sky_light.b, 0.01), 0.0, 1.0));
	float luma = dot(sky_light / (sky_light + vec3(1.0)), vec3(0.25, 0.62, 0.13));
	cloud *= smoothstep(0.17, 0.6, luma);
	float altitude = pow(smoothstep(-0.02, 0.80, reflected_ray.y), 0.57);
	vec3 sky_reflection = mix(vec3(0.53, 0.72, 0.88), vec3(0.075, 0.24, 0.54), altitude);
	sky_reflection = mix(sky_reflection, mix(vec3(0.46, 0.53, 0.65), vec3(0.99, 1.03, 1.08), luma), cloud * 0.72);
	bool near_pier = abs(p.x + 60.0) < 154.0 && p.y > -1595.0 && p.y < -923.0 && eye.y > 0.0;
	float pier = near_pier ? pier_silhouette(p, reflected_ray, pixel_span) : 0.0;
	sky_reflection = mix(sky_reflection, vec3(0.093, 0.138, 0.155), pier * 0.68);
	float alignment = max(dot(reflected_ray, normalize(sun_vector)), 0.0);
	float reflected = pow(alignment, 425.0) * 1.8 + pow(alignment, 25.0) * 0.12;
	float drifted_coast = d + rollers.b * 19.0 + chop.b * 5.0;
	float crest = sin(drifted_coast * 0.57 - time * 1.2);
	float surf = smoothstep(0.34, 0.97, crest) * exp(-abs(d - 1.3) * 0.074)
			* smoothstep(-0.20, 0.25, chop.b + short_waves.y + rollers.r);
	float edge = exp(-abs(d - 2.5 + chop.b * 2.0) * 0.63) * 0.34;
	vec3 color = mix(deep_color, tidal_color, shallow);
	color *= 1.0 + 0.34 * rollers.b + 0.17 * chop.b;
	float fresnel = 0.042 + 0.65 * pow(1.0 - facing, 4.3);
	color = mix(color, sky_reflection, fresnel);
	float foam = max(surf * 0.77, edge);
	color = mix(color, vec3(0.73, 0.85, 0.81), foam);
	if (city_twilight > 0.0) {
		vec3 water = mix(vec3(0.005, 0.017, 0.037), vec3(0.017, 0.060, 0.066), shallow);
		water *= 1.0 + 0.34 * swell + 0.17 * shoaling;
		vec3 sky = twilight_sky(reflected_ray, sun_vector, cloud, luma);
		sky *= mix(0.56, 1.0, smoothstep(-0.15, 0.065, reflected_ray.y));
		float pier_light = 0.0;
		if (near_pier) {
			sky = mix(sky, vec3(0.006, 0.012, 0.022), pier * 0.86);
			pier_light = pier_lantern_reflection(p, eye, normal, pixel_span);
		}
		float dusk_fresnel = 0.028 + 0.86 * pow(1.0 - facing, 4.2);
		water = mix(water, sky, dusk_fresnel);
		water = mix(water, TWILIGHT_FOAM, foam);
		water += vec3(1.0, 0.47, 0.17) * pier_light;
		color = mix(color, water, city_twilight);
		fresnel = mix(fresnel, dusk_fresnel, city_twilight);
	}
	float surroundings = 0.0;
	if (p.x > 1125.0 && p.x < 1262.0 && p.y > -1162.0 && p.y < -1124.0) {
		for (int i = 0; i < 12; i++) {
			vec2 local = (p - moorings[i].xy) / max(moorings[i].zw, vec2(0.1));
			float edge_of_hull = length(vec2(local.x / clamp(0.98 + local.y * 0.36, 0.46, 1.1), local.y));
			float softness = 0.035 + pixel_span * 0.075;
			float flooded = 1.0 - smoothstep(0.85, 1.33, edge_of_hull);
			float tiny_wake = abs(edge_of_hull - (1.11 + 0.034 * shoaling + drift.x * 0.06));
			float wavelet = 1.0 - smoothstep(0.0, softness, tiny_wake);
			surroundings = max(surroundings, flooded);
			color += mix(vec3(0.085, 0.135, 0.13), vec3(0.019, 0.034, 0.038), city_twilight)
					* wavelet * ripple_visibility;
		}
	}
	color = mix(color, color * vec3(0.43, 0.62, 0.66), surroundings * 0.81);
	// Intersect the reflected ray with the freeboard and deckhouse elevations.
	// This keeps hull reflections attached even when a vessel leaves the screen.
	if (p.y < -1000.0 && p.y > -2300.0) {
		for (int i = 0; i < 4; i++) {
			vec2 local = p - vessels[i].xy;
			if (dot(local, local) > 400.0 * 400.0) { continue; }
			vec2 axis = vessels[i].zw;
			vec2 across = vec2(axis.y, -axis.x);
			vec2 half_size = (i >= 2) ? vec2(9.8, 63.0) : (i == 1 ? vec2(5.0, 17.5) : vec2(3.0, 10.0));
			float height = (i >= 2) ? 5.7 : 2.4;
			vec2 ray = reflected_ray.xz / max(0.055, reflected_ray.y);
			vec2 waterline = vec2(dot(local, across), dot(local, axis)) / half_size;
			float contact = (1.0 - smoothstep(0.77, 1.33, length(waterline))) * 0.30;
			float mirror = 0.0;
			for (int band = 1; band <= 3; band++) {
				vec2 hit = local + ray * height * float(band) * 0.66;
				vec2 hull = vec2(dot(hit, across), dot(hit, axis)) / half_size;
				hull.x /= clamp(1.0 - pow(abs(hull.y), 4.0) * 0.6, 0.25, 1.0);
				float outline = max(abs(hull.x), abs(hull.y) * (band > 1 ? 1.22 : 1.0));
				mirror = max(mirror, 1.0 - smoothstep(0.88, 1.04 + pixel_span * 0.012, outline));
			}
			vec3 tint = i >= 2 ? vec3(0.085, 0.072, 0.067) : vec3(0.49, 0.57, 0.54);
			tint *= mix(vec3(1.0), vec3(0.15, 0.19, 0.24), city_twilight);
			color = mix(color, tint, mirror * fresnel * smoothstep(0.0, 0.08, reflected_ray.y));
			color *= 1.0 - contact;
		}
	}
	float aerial = smoothstep(970.0, 9350.0, distance_to_view);
	vec3 surface = mix(color, horizon_color, aerial * 0.995)
			+ vec3(1.0, 0.80, 0.55) * reflected * (1.0 - aerial * 0.86);
	if (city_twilight > 0.0) {
		float marine_layer = smoothstep(480.0, 6900.0, distance_to_view);
		surface = mix(surface, coastal_output(mix(color, TWILIGHT_MARINE_HAZE, marine_layer)), city_twilight);
	}
	ALBEDO = surface;
}

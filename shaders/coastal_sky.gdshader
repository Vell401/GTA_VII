shader_type sky;

#include "res://shaders/coastal_twilight.gdshaderinc"

uniform sampler2D panorama : source_color, repeat_enable, filter_linear_mipmap;
uniform float yaw = 0.21;
uniform vec3 sun_vector;
uniform float twilight = 0.0;
uniform float night = 0.0;

void sky() {
	vec2 at = vec2(SKY_COORDS.x + yaw, clamp(SKY_COORDS.y, 0.003, 0.997));
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	dx.x -= round(dx.x);
	dy.x -= round(dy.x);
	vec3 hdri = textureGrad(panorama, at, dx, dy).rgb;
	float altitude = max(EYEDIR.y, 0.0);
	float height = pow(smoothstep(-0.02, 0.80, altitude), 0.57);
	vec3 sun = normalize(sun_vector);
	float alignment = clamp(dot(EYEDIR, sun), 0.0, 1.0);
	float horizon = 1.0 - smoothstep(0.0, 0.47, altitude);
	vec3 clear_air = mix(vec3(0.53, 0.72, 0.88), vec3(0.075, 0.24, 0.54), height);
	clear_air += vec3(0.48, 0.22, 0.07) * pow(alignment, 7.0) * (0.25 + 0.75 * horizon);
	float luma = dot(hdri / (hdri + vec3(1.0)), vec3(0.25, 0.62, 0.13));
	float neutral = 1.0 - clamp((hdri.b - hdri.r) / max(hdri.b, 0.01), 0.0, 1.0);
	float cloud = smoothstep(0.39, 0.83, neutral) * smoothstep(0.17, 0.60, luma);
	vec3 cloud_color = mix(vec3(0.46, 0.53, 0.65), vec3(0.99, 1.03, 1.08), luma);
	cloud_color += vec3(0.22, 0.10, 0.005) * pow(alignment, 3.0);
	float falloff = mix(0.35, 0.87, smoothstep(0.0, 0.23, altitude));
	vec3 sky_color = mix(clear_air, cloud_color, cloud * falloff);
	// The directional light supplies the direct specular highlight. Keep the
	// photographic aureole in reflections and the solar disc in the visible sky.
	float visibility = 1.0 - 0.84 * cloud;
	sky_color += vec3(0.98, 0.58, 0.28) * pow(alignment, 180.0) * visibility;
	if (!AT_CUBEMAP_PASS) {
		float radius = length(EYEDIR - sun);
		float edge = max(fwidth(radius), 0.0004);
		float disc = 1.0 - smoothstep(0.0047 - edge, 0.0047 + edge, radius);
		sky_color += vec3(7.0, 5.2, 3.2) * visibility * disc;
	}
	// A high sheet of cirrus catches the last sunlight above the darker
	// marine layer. Use a second latitude in the same panorama, keeping
	// gradients continuous across its seam and in glossy reflections.
	float grazing = 1.0 - smoothstep(0.20, 0.62, sun.y);
	vec2 high_uv = vec2(at.x + 0.33, 0.5 + (at.y - 0.5) * 1.38);
	vec3 high_cloud = textureGrad(panorama, high_uv, dx * vec2(1.0, 1.38), dy * vec2(1.0, 1.38)).rgb;
	float pearl = (high_cloud.r - high_cloud.b * 0.62) / (high_cloud.r + 0.1);
	float veil = smoothstep(0.02, 0.36, pearl) * smoothstep(0.012, 0.16, altitude)
			* (1.0 - smoothstep(0.34, 0.62, altitude));
	float sunlit = grazing * pow(alignment, 2.5);
	// Keep the ochre marine layer close to the horizon. Higher up,
	// the cool sky shows through between the last illuminated wisps.
	float upper = smoothstep(0.0, mix(0.092, 0.175, alignment), altitude)
			* (1.0 - smoothstep(0.28, 0.81, altitude));
	float halo = 1.0 - smoothstep(0.83, 0.97, alignment);
	float scattering = halo * pow(alignment, 2.84) * (1.0 - smoothstep(0.162, 0.293, altitude));
	vec3 transmission = vec3(0.57, 0.69, 0.79) - vec3(0.46, 0.167, -0.164) * scattering;
	sky_color *= mix(vec3(1.0), transmission, halo * upper * mix(0.37, 1.0, grazing));
	sky_color += vec3(0.104, 0.145, 0.153) * sunlit * smoothstep(0.181, 0.31, altitude)
			* (1.0 - smoothstep(0.31, 0.76, altitude));
	sky_color += veil * (vec3(0.032, 0.039, 0.055) + vec3(0.104, 0.112, 0.138) * sunlit);
	sky_color += vec3(0.182, 0.11, 0.041) * sunlit * exp(-6.8 * altitude) * (1.0 + cloud);
	if (twilight > 0.0) {
		vec3 dusk = twilight_sky(EYEDIR, sun, cloud, luma);
		vec3 dark = mix(vec3(0.026, 0.038, 0.075), vec3(0.002, 0.005, 0.021), height);
		dark += vec3(0.014, 0.018, 0.032) * cloud * luma;
		sky_color = mix(sky_color, mix(dusk, dark, night), twilight);
	}
	COLOR = coastal_output(sky_color);
}

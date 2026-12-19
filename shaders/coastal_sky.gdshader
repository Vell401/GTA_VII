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
	if (twilight > 0.0) {
		vec3 dusk = twilight_sky(EYEDIR, sun, cloud, luma);
		vec3 dark = mix(vec3(0.026, 0.038, 0.075), vec3(0.002, 0.005, 0.021), height);
		dark += vec3(0.014, 0.018, 0.032) * cloud * luma;
		sky_color = mix(sky_color, mix(dusk, dark, night), twilight);
	}
	COLOR = coastal_output(sky_color);
}

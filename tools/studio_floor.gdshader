shader_type spatial;
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled;

uniform vec3 backdrop : source_color;
uniform float radius = 1.0;
varying vec2 floor_pos;

void vertex() {
	floor_pos = VERTEX.xz / radius;
}

void fragment() {
	// Fade the receiving surface into the clear colour, without blending.
	float pool = 1.0 - smoothstep(0.35, 4.5, length(floor_pos));
	ALBEDO = (OUTPUT_IS_SRGB ? vec3(.395, .435, .495) : vec3(.13, .15, .175)) * pool;
	vec3 edge = OUTPUT_IS_SRGB ? backdrop * vec3(.92, .91, .915) : backdrop;
	EMISSION = edge * (1.0 - .18 * pool);
}

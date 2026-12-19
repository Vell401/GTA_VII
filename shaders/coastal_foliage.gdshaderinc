#ifndef SOLID_FOLIAGE
uniform sampler2D canopy : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform float wind = 0.13;
global uniform float city_twilight;
varying vec3 canopy_tint;
varying vec3 leaf_normal;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(0.061, 0.029));
	float sway = sin(TIME * 1.35 + phase) * 0.69
			+ sin(TIME * 2.8 + phase + VERTEX.x * 0.65 + VERTEX.z * 0.42) * 0.31;
	float tip = smoothstep(0.17, 7.0, VERTEX.y);
	VERTEX.xz += vec2(0.91, 0.38) * sway * wind * (tip + 0.10);
	leaf_normal = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * NORMAL, 0.0)).xyz);
	float exposed = clamp(tip * 0.48 + length(VERTEX.xz) * 0.16, 0.0, 1.0);
	// Convert the authored sRGB pigment once per vertex, before MSAA interpolation.
	vec3 tint = COLOR.rgb;
#ifndef SOLID_FOLIAGE
	// Atlas and vertex pigments both shade the leaves. Keep the inner sprays legible.
	if (COLOR.a > 0.5) {
		tint = mix(tint, vec3(1.0), 0.17);
	}
#endif
	canopy_tint = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
#ifdef SOLID_FOLIAGE
	canopy_tint *= mix(0.84, 1.06, exposed);
#else
	canopy_tint *= mix(0.98, 1.35, exposed);
	if (COLOR.a < 0.5) {
		canopy_tint *= OUTPUT_IS_SRGB ? 1.58 : 2.85;
	}
#endif
}

void fragment() {
	vec3 pigment = canopy_tint;
#ifndef SOLID_FOLIAGE
	vec4 leaf = texture(canopy, UV);
	// Jacaranda sprays use the leaf's green channel for petal veins. Only
	// the atlas controls coverage, including in the shadow pass.
	pigment *= COLOR.a < 0.5 ? leaf.ggg : leaf.rgb;
	ALPHA = leaf.a;
	vec2 footprint = fwidth(UV) * vec2(textureSize(canopy, 0));
	float span = max(footprint.x, footprint.y);
	// Keep gaps between fronds at street distances. The coarsest mips
	// include dark transparent texels, especially along the outer silhouette.
	ALPHA_SCISSOR_THRESHOLD = 0.43 - 0.10 * smoothstep(2.0, 22.0, span)
			- 0.11 * smoothstep(90.0, 260.0, span);
	float fringe = smoothstep(7.0, 64.0, span) * (1.0 - leaf.a);
	pigment *= 1.0 + fringe * (OUTPUT_IS_SRGB ? 0.48 : 1.15);
#endif
	NORMAL = normalize(leaf_normal);
	ALBEDO = clamp(pigment, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.78;
	SPECULAR = 0.16;
	BACKLIGHT = ALBEDO * vec3(0.39, 0.37, 0.22);
	EMISSION = ALBEDO * (1.0 - city_twilight) * vec3(0.085, 0.095, 0.074);
}

#ifndef SOLID_FOLIAGE
uniform sampler2D canopy : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform float wind = 0.13;
varying float canopy_dapple;
varying vec3 leaf_normal;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(0.061, 0.029));
	float sway = sin(TIME * 1.35 + phase) * 0.69
			+ sin(TIME * 2.8 + phase + VERTEX.x * 0.65 + VERTEX.z * 0.42) * 0.31;
	float tip = smoothstep(0.17, 7.0, VERTEX.y);
	VERTEX.xz += vec2(0.91, 0.38) * sway * wind * (tip + 0.10);
	leaf_normal = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * NORMAL, 0.0)).xyz);
	canopy_dapple = mix(0.76, 1.11, clamp(tip * 0.48 + length(VERTEX.xz) * 0.16, 0.0, 1.0));
}

void fragment() {
#ifdef SOLID_FOLIAGE
	vec4 leaf = vec4(1.0);
#else
	vec4 leaf = texture(canopy, UV);
#endif
	// MSAA can extrapolate vertex colors outside a subpixel leaflet.
	vec3 tint = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
	vec3 shade = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	NORMAL = normalize(leaf_normal);
	ALBEDO = leaf.rgb * shade * canopy_dapple * 1.20;
#ifndef SOLID_FOLIAGE
	ALPHA = leaf.a;
	// Preserve the coverage of narrow leaflets when mipmaps merge their silhouettes.
	vec2 footprint = fwidth(UV) * vec2(textureSize(canopy, 0));
	ALPHA_SCISSOR_THRESHOLD = mix(0.43, 0.17, smoothstep(1.4, 17.0, max(footprint.x, footprint.y)));
#endif
	ROUGHNESS = 0.76;
	SPECULAR = 0.19;
	BACKLIGHT = leaf.rgb * shade * vec3(0.25, 0.29, 0.14);
}

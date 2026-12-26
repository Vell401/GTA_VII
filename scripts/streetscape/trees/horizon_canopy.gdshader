shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_disabled, shadows_disabled;

global uniform float city_twilight;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
varying vec3 pigment;
varying vec2 branch_uv;

void vertex() {
	// CUSTOM0 is the centre of the corresponding near MultiMesh and its
	// earliest disappearance radius, including the near batch hysteresis.
	vec3 near_origin = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
	float distance_near = distance(near_origin, CAMERA_POSITION_WORLD);
	float spread = smoothstep(CUSTOM0.w - 85.0, CUSTOM0.w, distance_near);
	// UV stores the actual root on the tile, not a texture lookup. Slim
	// each crown into its own stem while the detailed geometry covers it.
	// Keep the upper skyline when viewing the island from high altitude.
	float extent = 3600.0 + 1500.0 * smoothstep(500.0, 1300.0, CAMERA_POSITION_WORLD.y);
	float distance_far = distance(MODEL_MATRIX * vec4(UV.x, VERTEX.y, UV.y, 1.0),
			vec4(CAMERA_POSITION_WORLD, 1.0));
	spread *= 1.0 - smoothstep(extent - 375.0, extent, distance_far);
	// Oblique projection avoids vertical streaks on the sides of crowns.
	branch_uv = (VERTEX.xz + VERTEX.y * vec2(.68, -.75)) / 36.0;
	VERTEX.xz = mix(UV, VERTEX.xz, spread);
	if (spread <= 0.0) {
		// Fully degenerate triangles cannot leave one-pixel vertical slivers.
		VERTEX.y = CUSTOM0.y;
	}
	// Vertex tints are stored in the same authored space as coastal_foliage.
	pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	float leaves = texture(dapple, branch_uv).r - .5;
	ALBEDO = pigment * (1.0 + leaves * (OUTPUT_IS_SRGB ? .62 : 1.15));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * (1.0 - city_twilight) * vec3(0.075, 0.085, 0.075);
}

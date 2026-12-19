shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Each triangle has one finish. The vertex colour holds the paint in sRGB
// and roughness. UV and UV2 hold emission in the renderer's colour space
// and metallic. At this distance the scan's small grain is subpixel.
void fragment() {
	vec3 paint = COLOR.rgb;
	ALBEDO = OUTPUT_IS_SRGB ? paint : mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)),
			step(vec3(0.04045), paint));
	ROUGHNESS = COLOR.a;
	EMISSION = vec3(UV, UV2.x);
	METALLIC = UV2.y;
}

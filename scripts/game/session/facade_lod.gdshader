shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The upper band marks a paintable wall. Decode the original metal
// fraction here, before interpolation. Shop windows and signs stay intact.
uniform vec3 wall_tint = vec3(1.0);

void vertex() {
	if (UV2.y > 0.5) {
		COLOR.rgb = min(COLOR.rgb * wall_tint, vec3(1.0));
		UV2.y -= 0.6;
	}
	UV2.y = clamp(UV2.y * 2.5, 0.0, 1.0);
}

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

shader_type canvas_item;
render_mode unshaded;

// Distances in the mesh are metres. Screen widths are in HUD pixels.
// Each join has a left and right vertex, offset along the normal in UV.
uniform float map_zoom = 1.0;
varying float distance_across;
varying float outer_radius;

void vertex() {
	distance_across = 0.0;
	outer_radius = 1.0;
	if (CUSTOM1.z > map_zoom) {
		// Collapse roofs and street markings below their legibility limits.
		VERTEX = vec2(0.0);
	} else if (CUSTOM0.z > 0.0) {
		float width = clamp(CUSTOM0.x * map_zoom, CUSTOM0.y, CUSTOM0.z) + CUSTOM0.w;
		outer_radius = 0.5 * (width + 1.0);
		distance_across = CUSTOM1.w * outer_radius;
		VERTEX += (CUSTOM1.xy + UV * outer_radius) / map_zoom;
	}
}

void fragment() {
	COLOR.a *= clamp(outer_radius - abs(distance_across), 0.0, 1.0);
}

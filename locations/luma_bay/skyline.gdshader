shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

global uniform float city_twilight;
varying flat float variant;
varying flat float floors;
varying flat vec2 span;
varying vec2 facade;

#include "res://shaders/site_noise.gdshaderinc"

void vertex() {
	// Use the observer for both the colour and shadow passes. Lower a whole
	// parcel behind the terrain as it leaves the horizon, keeping every wall
	// opaque and its floor height constant even during a camera sweep.
	vec2 parcel = INSTANCE_CUSTOM.xy * 4096.0 - 2048.0;
	vec3 observer = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float range_m = distance(parcel, observer.xz);
	float coverage = smoothstep(155.0, 265.0, range_m)
			* (1.0 - smoothstep(2300.0, 2940.0, range_m))
			* (1.0 - smoothstep(0.64, 0.88, MAIN_CAM_INV_VIEW_MATRIX[2].y))
			* (1.0 - smoothstep(430.0, 720.0, observer.y));

	floors = round(INSTANCE_CUSTOM.z * 16.0);
	variant = INSTANCE_CUSTOM.w;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	if (floors < 0.5) {
		span = vec2(1.0);
		facade = UV;
		variant += UV2.x;
	} else if (abs(NORMAL.y) < 0.5) {
		float width = abs(NORMAL.x) > 0.5 ? size.y : size.x;
		span = vec2(max(2.0, round(width / mix(2.5, 4.1, variant))), floors);
		facade = vec2(abs(NORMAL.x) > 0.5 ? VERTEX.z : VERTEX.x, VERTEX.y) + 0.5;
	} else {
		span = size;
		facade = VERTEX.xz + 0.5;
		floors = -1.0;
	}
	if (coverage <= 0.0) {
		VERTEX = vec3(0.0);
	} else {
		VERTEX.y -= 36.0 * (1.0 - coverage) * (1.0 - coverage) / length(MODEL_MATRIX[1].xyz);
	}
}

void fragment() {
	vec2 grid = facade * span;
	vec2 pixel = max(fwidth(grid), vec2(0.001));
	float scale = max(pixel.x, pixel.y);
	vec3 paint = COLOR.rgb;
	ROUGHNESS = 0.87;
	if (floors > 0.5) {
		// Different rhythms for glazed offices, tall paired windows, recessed
		// balconies and masonry piers. Filter details as they become subpixel.
		float detail = 1.0 - smoothstep(0.28, 1.0, scale);
		vec2 edge = abs(fract(grid) - 0.5);
		vec2 glazing = vec2(0.26, 0.29);
		float bay = abs(facade.x - 0.5);
		float reveal = 0.0;
		if (variant < 0.27) {
			glazing = vec2(0.46, 0.35);
			reveal = 0.48;
		} else if (variant < 0.55) {
			glazing = vec2(0.22, 0.33);
			reveal = smoothstep(0.18, 0.23, bay) * 0.40;
		} else if (variant < 0.82) {
			glazing = vec2(0.40, 0.32);
			reveal = (1.0 - smoothstep(0.23, 0.26, bay)) * 0.89;
		} else {
			reveal = 0.61 * smoothstep(0.26, 0.30, bay);
		}
		vec2 opening = 1.0 - smoothstep(glazing - pixel * 0.5, glazing + pixel * 0.5, edge);
		float glass = mix(4.0 * glazing.x * glazing.y, opening.x * opening.y, detail);
		float suite = site_cell(floor(grid) + variant * 91.3);
		float lit = mix(0.16, step(0.84, suite), detail);
		vec3 pane = mix(vec3(0.13, 0.20, 0.25), vec3(0.51, 0.60, 0.66),
				facade.y * 0.35 + mix(0.22, suite * 0.47, detail));
		float slab = smoothstep(0.42 - pixel.y * 0.5, 0.42 + pixel.y * 0.5, edge.y);
		float shade = 1.0 - reveal * mix(0.65, 1.0 - slab, detail) * 0.61;
		paint = mix(paint * shade, pane, glass) * mix(0.48, 0.97, smoothstep(0.0, 0.93, facade.y));
		ROUGHNESS = mix(0.83, 0.33, glass);
		EMISSION = vec3(1.0, 0.54, 0.21) * lit * glass * city_twilight * 0.88;
	} else if (floors < -0.5) {
		vec2 rim = min(facade, 1.0 - facade) * span;
		float parapet = 1.0 - smoothstep(0.1, 0.5 + scale, min(rim.x, rim.y));
		paint = mix(paint * vec3(0.71, 0.74, 0.78), paint, parapet);
	} else {
		// A notched crown with a short visible trunk and two supporting limbs.
		// Lose the small leaf gaps first, keeping the large clumps on the hills.
		vec2 p = (facade - vec2(0.5, 0.37)) * vec2(2.2, 2.92);
		float clump = site_noise(facade * 5.7 + variant * 73.1);
		float fleck = mix(site_noise(facade * 27.0 + variant * 13.8), 0.5, smoothstep(0.02, 0.10, scale));
		float crown = 0.28 + clump * 0.78 + fleck * 0.52;
		if (dot(p, p) > crown) {
			float trunk = abs(facade.x - 0.5 + (fract(variant) - 0.5) * 0.048 * (1.0 - facade.y));
			float fork = abs(trunk - (0.72 - facade.y) * 1.09);
			if (facade.y < 0.41 || (trunk > 0.024 && fork > 0.019)) {
				discard;
			}
			paint = vec3(0.28, 0.21, 0.15);
		} else {
			paint *= (0.38 + 0.48 * clump + 0.54 * fleck) * (1.09 - facade.y * 0.60);
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? paint : paint * paint;
}

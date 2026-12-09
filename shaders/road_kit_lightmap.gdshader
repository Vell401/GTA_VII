shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D pools : filter_nearest, repeat_disable;
uniform sampler2D surface_texture : source_color, hint_default_white;
uniform vec2 grid_origin;
uniform vec4 surface_tint : source_color = vec4(1.0);
varying vec3 local_point;
varying float upward;

void vertex() {
	local_point = VERTEX;
	upward = NORMAL.y;
}

void fragment() {
	float distant = smoothstep(18.0, 62.0, length(VERTEX));
	if (distant < 0.001 || upward <= 0.02) {
		discard;
	}
	ivec2 atlas = textureSize(pools, 0);
	ivec2 cell = clamp(ivec2(floor((local_point.xz - grid_origin) / 12.0)),
			ivec2(0), ivec2(atlas.x / 8 - 1, atlas.y - 1));
	float incident = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 pool = texelFetch(pools, ivec2(cell.x * 8 + i, cell.y), 0);
		if (pool.w <= 0.0) {
			break;
		}
		vec2 delta = (local_point.xz - pool.xz) / pool.w;
		float spread = max(0.0, 1.0 - dot(delta, delta));
		float level = 1.0 - smoothstep(1.1, 2.55, abs(local_point.y - pool.y));
		incident += spread * spread * spread * level;
	}
	if (incident <= 0.001) {
		discard;
	}
	vec3 warm = OUTPUT_IS_SRGB ? vec3(0.85, 0.66, 0.45) : vec3(1.0, 0.65, 0.36);
	vec3 base = surface_tint.rgb * texture(surface_texture, UV).rgb;
	ALBEDO = base * warm * (OUTPUT_IS_SRGB ? 0.70 : 0.90);
	ALPHA = clamp(incident, 0.0, 1.15) * distant * smoothstep(0.02, 0.62, upward);
}

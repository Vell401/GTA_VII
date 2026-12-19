shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The same palette and additive pools as road_kit_lightmap.gdshader.
// The nearest point of this LOD is already beyond the full lamp fade.
uniform sampler2D surface_texture : source_color, filter_nearest;
uniform sampler2D surface_orm : filter_nearest;
uniform sampler2D surface_emission : source_color, filter_nearest;
uniform sampler2D pools : filter_nearest, repeat_disable;
uniform vec2 grid_origin;
varying vec3 local_point;
varying float upward;

void vertex() {
	local_point = VERTEX;
	upward = NORMAL.y;
}

float lamp_strength() {
	if (upward <= 0.02) {
		return 0.0;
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
	return incident > 0.001 ? min(incident, 1.15) * smoothstep(0.02, 0.62, upward) : 0.0;
}

void fragment() {
	vec3 base = texture(surface_texture, UV).rgb;
	vec3 orm = texture(surface_orm, UV).rgb;
	ALBEDO = base;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	SPECULAR = 0.5;
	EMISSION = texture(surface_emission, UV).rgb + base * vec3(1.0, 0.65, 0.36) * 0.90 * lamp_strength();
}

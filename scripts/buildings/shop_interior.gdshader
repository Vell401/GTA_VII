shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float city_twilight;
uniform sampler2D shop_prints : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wood_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 room_position;
varying vec3 room_normal;

void vertex() {
	room_position = VERTEX;
	room_normal = NORMAL;
}

vec3 to_display(vec3 linear_color) {
	return mix(linear_color * 12.92, 1.055 * pow(linear_color, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), linear_color));
}

// Each counter has two pendant lamps and a continuous shelf light at the back.
// Baking their diffuse contribution into the fit-out keeps the source attached
// to its merchandise as the street light pool follows the player.
float pendant_light(vec3 at, vec3 n) {
	vec3 delta = at - room_position;
	float d2 = max(dot(delta, delta), 0.01);
	return max(dot(n, delta * inversesqrt(d2)), 0.0) / (1.0 + d2 * 0.50);
}

void fragment() {
	vec3 paint = COLOR.rgb;
	bool printed = UV.x > 0.0001;
	vec3 linear_color = pow(paint, vec3(2.2));
	if (printed) {
		vec3 ink = texture(shop_prints, UV).rgb;
		linear_color = OUTPUT_IS_SRGB ? pow(ink, vec3(2.2)) : ink;
	}
	float code = COLOR.a;
	bool wood = code > 0.64 && code < 0.79;
	bool glaze = code > 0.40 && code < 0.58;
	bool metal = code > 0.18 && code < 0.34;
	bool bulb = code < 0.16;
	float wood_luma = 0.50;
	if (wood) {
		vec3 n = abs(normalize(room_normal));
		vec2 grain_uv = n.y > 0.60 ? room_position.xz : (n.z > n.x ? room_position.xy : room_position.zy);
		vec3 grain = texture(wood_map, grain_uv.yx * vec2(0.86, 0.47)).rgb;
		wood_luma = dot(grain, vec3(0.299, 0.587, 0.114));
		linear_color *= 0.76 + wood_luma * 0.55;
	}
	ALBEDO = OUTPUT_IS_SRGB ? to_display(linear_color) : linear_color;
	ROUGHNESS = wood ? 0.48 + 0.17 * wood_luma : (glaze ? 0.29 : (metal ? 0.34 : 0.77));
	METALLIC = metal ? 0.55 : 0.0;
	SPECULAR = glaze ? 0.60 : 0.34;
	vec3 n = normalize(room_normal);
	float pendants = pendant_light(vec3(-2.05, 2.84, 1.92), n) + pendant_light(vec3(2.05, 2.84, 1.92), n);
	float shelf = smoothstep(2.6, 4.7, room_position.z) * (0.32 + 0.19 * n.y - 0.11 * n.z);
	float ambient = 0.16 + 0.085 * n.y;
	float intensity = (pendants * 1.45 + shelf + ambient) * mix(0.72, 1.28, city_twilight);
	vec3 fill = bulb ? vec3(1.72, 1.30, 0.75) : linear_color * vec3(1.0, 0.81, 0.58) * intensity;
	EMISSION = OUTPUT_IS_SRGB ? to_display(fill) : fill;
}

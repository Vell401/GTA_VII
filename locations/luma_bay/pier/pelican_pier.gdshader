shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D fibres : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

// UV and UV2 hold the coordinates and size of each cut in local metres.
// The atlas runs vertically. Keep it aligned even when the pier is rotated.
varying vec2 board;
varying vec2 size_m;
varying vec3 deck_normal;

void vertex() {
	bool fore_aft = UV2.y > UV2.x;
	board = fore_aft ? UV : UV.yx;
	size_m = fore_aft ? UV2 : UV2.yx;
	TANGENT = fore_aft ? vec3(1., 0., 0.) : vec3(0., 0., 1.);
	BINORMAL = TANGENT.zyx;
	deck_normal = normalize(MODELVIEW_NORMAL_MATRIX[1]);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4));
	}
}

void fragment() {
	// Measure the pixel on the deck plane. Direct UV derivatives on a
	// bevel facing the camera would keep its hard highlight all the way
	// to the horizon, long after the seam itself falls below one pixel.
	float pixel = 2.0 * abs(VERTEX.z) / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float footprint = pixel / max(abs(dot(normalize(VERTEX), deck_normal)), 0.04);
	float bevel = 1.0 - smoothstep(0.003, 0.012, footprint);
	float detail = 1.0 - smoothstep(0.009, 0.068, footprint);
	vec2 uv = board * vec2(1.48, 0.31) + fract(COLOR.a * vec2(7.84, 11.02));
	float wood = texture(fibres, uv).r - 0.285;
	float streak = texture(fibres, uv * vec2(2.27, 1.38)).g - 0.193;
	vec2 grain = texture(relief, uv).rg * 2.0 - 1.0;
	float tone = clamp(1.0 + (wood * 2.45 + streak * 1.5) * (0.25 + 0.75 * detail), 0.59, 1.44);

	// Flush countersunk fittings fade out with their pixel coverage. No
	// separate coplanar faces or miniature shadows on the distant walkway.
	vec2 edge = min(board, size_m - board);
	vec2 pin = edge - vec2(0.041, 0.067);
	float radius = length(pin);
	float aa = max(0.00055, footprint * 0.55);
	float visible = 1.0 - smoothstep(0.003, 0.014, aa);
	float bore = (1.0 - smoothstep(0.012 - aa, 0.012 + aa, radius)) * visible;
	float head = (1.0 - smoothstep(0.009 - aa, 0.009 + aa, radius)) * visible;
	float drive = (1.0 - smoothstep(0.003 - aa, 0.003 + aa, radius)) * visible;
	// Integrate a 7 mm joint across this pixel instead of sampling one
	// side of a crack. This works even without temporal anti-aliasing.
	float d = min(edge.x, edge.y);
	float seam = clamp((min(d + aa, 0.0035) - max(d - aa, -0.0035)) / (2.0 * aa), 0.0, 1.0);
	tone *= 1.0 - 0.82 * seam * detail;
	vec3 base = COLOR.rgb * (OUTPUT_IS_SRGB ? sqrt(tone) : tone);
	ALBEDO = mix(base, base * 0.16, bore);
	ALBEDO = mix(ALBEDO, (OUTPUT_IS_SRGB ? vec3(0.68, 0.61, 0.48) : vec3(0.42, 0.33, 0.19)) * (1.0 - 0.9 * drive), head);
	METALLIC = head * 0.87;
	ROUGHNESS = mix(clamp(0.68 - wood * 0.75, 0.51, 0.8), 0.39, head);
	vec2 slope = mix(grain * 0.54 * detail, pin * 31.0, head);
	NORMAL = normalize(mix(deck_normal, NORMAL, bevel) + slope.x * TANGENT + slope.y * BINORMAL);
}

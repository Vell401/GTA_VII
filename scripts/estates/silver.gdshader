shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D reflection : source_color, filter_linear;
void fragment() {
	vec2 p = abs(UV-0.5)-vec2(0.47,0.445);
	if (length(max(p,0.0))>0.042) { discard; }
	vec3 reflected = texture(reflection, vec2(1.0-UV.x,UV.y)).rgb;
	ALBEDO = reflected * vec3(0.91,0.95,0.93) + vec3(0.009,0.013,0.012);
}

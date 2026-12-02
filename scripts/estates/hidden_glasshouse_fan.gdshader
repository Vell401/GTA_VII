shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float t = TIME * 4.75 + MODEL_MATRIX[3].z;
	mat2 spin = mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)));
	VERTEX.xy = spin * VERTEX.xy;
	NORMAL.xy = spin * NORMAL.xy;
}
void fragment() {
	ALBEDO = vec3(.32,.44,.40);
	METALLIC = .40;
	ROUGHNESS = .47;
}

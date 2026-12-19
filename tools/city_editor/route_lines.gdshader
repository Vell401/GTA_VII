shader_type canvas_item;
render_mode unshaded;

// The graph changes with the document, while the camera changes every
// frame. Read geometry by index so the ribbon remains a constant pixel width.
uniform sampler2D routes : filter_nearest, repeat_disable;
uniform mat4 view_projection;
uniform vec4 near_plane;
uniform vec2 canvas;
uniform vec4 ink : source_color;
uniform int point_count;
uniform int quad_count;
uniform float line_width;
varying float distance_px;
varying flat float half_width;

vec4 read_point(int i) {
	return texelFetch(routes, ivec2(i % 1024, i / 1024), 0);
}

bool in_front(vec3 p) {
	return dot(near_plane, vec4(p, 1.0)) >= 0.0;
}

vec2 pixel(vec3 p) {
	vec4 clip = view_projection * vec4(p, 1.0);
	return (vec2(0.5) + clip.xy * vec2(0.5, -0.5) / clip.w) * canvas;
}

vec2 normal_to(vec2 d) {
	return vec2(-d.y, d.x) * inversesqrt(max(dot(d, d), 1e-10));
}

vec2 join_normals(vec2 n, vec2 other) {
	float denom = 1.0 + dot(n, other);
	return denom > 0.125 ? (n + other) / denom : n;
}

// Each segment has two triangles. Match the join at both ends to the
// adjacent segment and never bridge two lanes or the camera's near plane.
vec2 segment_vertex(int index, bool right, float offset) {
	vec4 a = read_point(index);
	if (a.w == 0.0 || !in_front(a.xyz)) {
		return vec2(0.0);
	}
	vec4 b = read_point(index + 1);
	if (!in_front(b.xyz)) {
		return vec2(0.0);
	}
	vec2 p = pixel(a.xyz);
	vec2 q = pixel(b.xyz);
	vec2 n = normal_to(q - p);
	if (right && b.w != 0.0) {
		vec3 after = read_point(index + 2).xyz;
		if (in_front(after)) {
			n = join_normals(n, normal_to(pixel(after) - q));
		}
	} else if (!right && a.w < 0.0) {
		vec3 before = read_point(index - 1).xyz;
		if (in_front(before)) {
			n = join_normals(n, normal_to(p - pixel(before)));
		}
	}
	return (right ? q : p) + n * offset;
}

// Only the first point of a visible run emits an arrow. A route may
// leave the camera's forward half-space and enter it again several times.
vec2 arrow_vertex(int wing, bool right, float offset) {
	int first = wing / 2;
	vec4 head = read_point(first);
	if (head.w == 0.0 || !in_front(head.xyz)) {
		return vec2(0.0);
	}
	if (head.w < 0.0 && in_front(read_point(first - 1).xyz)) {
		return vec2(0.0);
	}
	int last = first + int(abs(head.w));
	for (int i = first + 1; i <= last; ++i) {
		if (!in_front(read_point(i).xyz)) {
			last = i - 1;
			break;
		}
	}
	if (last == first || distance(pixel(head.xyz), pixel(read_point(last).xyz)) <= 50.0) {
		return vec2(0.0);
	}
	int middle = first + (last - first + 1) / 2;
	vec2 p = pixel(read_point(middle - 1).xyz);
	vec2 q = pixel(read_point(middle).xyz);
	vec2 direction = q - p;
	vec2 along = direction / max(length(direction), 0.00001);
	vec2 up = vec2(-along.y, along.x);
	vec2 mid = (p + q) * 0.5;
	vec2 l = mid - along * 5.0 - up * 3.15;
	vec2 r = mid - along * 5.0 + up * 3.15;
	vec2 n1 = normal_to(mid - l);
	vec2 n2 = normal_to(r - mid);
	vec2 tip = mid + join_normals(n1, n2) * offset;
	return wing % 2 == 0 ? (right ? tip : l + n1 * offset)
			: (right ? r + n2 * offset : tip);
}

void vertex() {
	int quad = INSTANCE_ID * 1024 + VERTEX_ID / 6;
	int vertex = VERTEX_ID % 6;
	bool right = vertex == 1 || vertex == 3 || vertex == 4;
	float side = (vertex == 0 || vertex == 1 || vertex == 3) ? -1.0 : 1.0;
	bool arrow = quad >= point_count;
	half_width = arrow ? 0.9 : line_width * 0.5;
	distance_px = side * (half_width + 1.0);
	if (!arrow) {
		VERTEX = segment_vertex(quad, right, distance_px);
	} else if (quad < quad_count) {
		VERTEX = arrow_vertex(quad - point_count, right, distance_px);
	} else {
		VERTEX = vec2(0.0);
	}
	COLOR = vec4(ink.rgb, arrow ? 0.85 : ink.a);
}

void fragment() {
	// A one-pixel fringe matches the weight of the draft's antialiased lines.
	COLOR.a *= clamp(half_width + 0.59 - abs(distance_px), 0.0, 1.0);
}

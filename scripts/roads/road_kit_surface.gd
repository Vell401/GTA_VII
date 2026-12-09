extends RefCounted

## The imported surfaces are cut against a small triangular survey grid once per
## kit variant. Paint, kerb faces and collision then use precisely the same planes.
const Parts := preload("res://scripts/roads/road_parts.gd")
const Profile := preload("res://scripts/roads/northspan_profile.gd")
const ASPHALT := "Fine charcoal road aggregate"
const WHITE := "White road paint"
const YELLOW := "Ochre centre line"
const JOINT := "Sealed sidewalk joint"
const SOLIDS := [ASPHALT, Profile.SIDEWALK, Profile.CURB, "Salt washed pier concrete",
		"Sea green box girder steel", "Galvanized rail caps"]
const FIT_SHADER := preload("res://scripts/roads/road_kit_fit.gdshader")

static var _sources := {}
var mesh := ArrayMesh.new()
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var solid_vertices := PackedVector3Array()
var solid_controls := PackedInt32Array()
var solid_indices := PackedInt32Array()
var _weld := {}
var id: String
var form: String
var rotation := 0
var first: Vector2
var second: Vector2
var lane_a: int
var lane_b: int
var walk_a: bool
var walk_b: bool
var radius := 0.0
var length := 32.0
var triangles := 0
var gaps := 0

class Vertex:
	var p: Vector3
	var n: Vector3
	var uv: Vector2
	var tangent: Vector3
	var hand: float

	func between(b: Vertex, t: float) -> Vertex:
		var v := Vertex.new()
		v.p = p.lerp(b.p, t)
		v.n = n.lerp(b.n, t)
		v.uv = uv.lerp(b.uv, t)
		v.tangent = tangent.lerp(b.tangent, t)
		v.hand = hand
		return v

class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var controls := PackedVector2Array()
	var colors := PackedColorArray()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	var far_indices := PackedInt32Array()
	var weld := {}

	func vertex(v: Vertex, p: Vector3, anchor: Vector2, color: Color) -> int:
		var key := [p, anchor, v.n, v.uv, color]
		if weld.has(key):
			return weld[key]
		var i := points.size()
		weld[key] = i
		points.append(p)
		normals.append(v.n.normalized())
		uvs.append(v.uv)
		controls.append(anchor)
		colors.append(color)
		var t := v.tangent.normalized()
		tangents.append_array(PackedFloat32Array([t.x, t.y, t.z, v.hand]))
		return i

	func commit(target: ArrayMesh, mat: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = controls
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_INDEX] = indices
		var lods := {}
		if not far_indices.is_empty() and far_indices.size() < indices.size():
			lods[.10] = far_indices
		target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		target.surface_set_material(target.get_surface_count() - 1, mat)


static func _source(part: String) -> ArrayMesh:
	if not _sources.has(part):
		var packed := load(Parts.PARTS[part].path) as PackedScene
		var state := packed.get_state()
		for i in state.get_node_count():
			for j in state.get_node_property_count(i):
				if state.get_node_property_name(i, j) == &"mesh":
					_sources[part] = state.get_node_property_value(i, j)
	return _sources[part]


static func dimensions(name: String) -> Vector2:
	return Parts.PROFILES[name]


func compile(part: String, kind: String, quadrant: int, lanes: Vector2i, walks: Vector2i,
		fine: bool, finishes: Dictionary) -> void:
	id = part
	form = kind
	rotation = quadrant
	lane_a = lanes.x
	lane_b = lanes.y
	walk_a = walks.x > 0
	walk_b = walks.y > 0
	var spec: Dictionary = Parts.PARTS[part]
	first = dimensions(spec.ports[0].profile)
	second = first
	if form == "corner":
		first = dimensions(spec.ports[quadrant].profile)
		second = dimensions(spec.ports[(quadrant + 1) % spec.ports.size()].profile)
	if part.contains("curve"):
		var out: Array = spec.ports[1].out
		var angle := atan2(out[1], out[0])
		var end: Array = spec.ports[1].at
		radius = float(end[0]) / sin(angle)
		length = absf(radius * angle)
	elif form in ["run", "path"]:
		length = float(spec.ports[1].at[0])
	var step := 1.25 if fine else 8.0
	var bounds: Array = spec.bounds
	if form == "corner":
		var end: float = spec.ports[0].at[0]
		var fillet := 3.8 if id.begins_with("street") else 4.8
		xs = _junction_axis(second, fillet, end, step)
		zs = _junction_axis(first, fillet, end, step)
	elif form == "back":
		var end: float = spec.ports[0].at[0]
		var branch := dimensions(spec.ports[1].profile)
		var axial := _junction_axis(branch, 3.8 if id.begins_with("street") else 4.8, end, step)
		for i in range(axial.size() - 1, 0, -1):
			xs.append(-axial[i])
		xs.append_array(axial)
		zs = _axis([-first.y, -first.x - .28, -first.x, 0.0], step)
	elif form == "bulb":
		xs = _axis([bounds[0][0], 0.0, bounds[1][0]], step)
		zs = _axis([bounds[0][2], -first.y, -first.x, 0.0, first.x, first.y, bounds[1][2]], step)
	elif form == "path":
		xs = _axis([0.0, length], step)
		zs = _axis([first.x + .28, first.y], 1.1)
	else:
		xs = _axis([0.0, length], step)
		var outer := maxf(first.y, float(bounds[1][2])) if is_zero_approx(radius) else first.y
		var cuts := [-outer, -first.y, -first.x - .28, -first.x, 0.0, first.x, first.x + .28, first.y, outer]
		if id == "avenue_to_street":
			cuts.append_array([-6.4, -3.98, -3.7, 3.7, 3.98, 6.4])
			cuts.sort()
		zs = _axis(cuts, step)
	var groups := {}
	var source := _source(part)
	for i in source.get_surface_count():
		var original := source.surface_get_material(i) as StandardMaterial3D
		_compile_surface(source.surface_get_arrays(i), original, groups, finishes)
	for key: String in groups:
		var section: Surface = groups[key]
		if not section.indices.is_empty():
			section.commit(mesh, finishes[key])
	mesh.resource_name = part
	_weld.clear()

static func _junction_axis(dim: Vector2, fillet: float, end: float, step: float) -> PackedFloat32Array:
	var throat := dim.x + fillet
	var values := [0.0, dim.x, dim.x + .28, dim.y, throat, throat + 1.16, throat + 6.6, end]
	values.sort()
	return _axis(values, step)


static func _axis(values: Array, step: float) -> PackedFloat32Array:
	var result := PackedFloat32Array([float(values[0])])
	for k in range(1, values.size()):
		var a: float = result[-1]
		var b: float = values[k]
		if b - a < .001:
			continue
		var count := ceili((b - a) / step)
		for i in range(1, count + 1):
			result.append(lerpf(a, b, i / float(count)))
	return result


func _compile_surface(arrays: Array, mat: StandardMaterial3D, groups: Dictionary, finishes: Dictionary) -> void:
	var name := mat.resource_name
	if form == "path" and name not in [Profile.SIDEWALK, JOINT]:
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var vertices: Array[Vertex] = []
	for i in points.size():
		var v := Vertex.new()
		v.p = points[i]
		v.n = normals[i]
		v.uv = uvs[i] if not uvs.is_empty() else Vector2(v.p.x, v.p.z) * .32
		v.tangent = Vector3(tangents[4 * i], tangents[4 * i + 1], tangents[4 * i + 2]) if not tangents.is_empty() else Vector3.RIGHT
		v.hand = tangents[i * 4 + 3] if not tangents.is_empty() else 1.0
		_parameterize(v)
		vertices.append(v)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var deck := id in ["avenue_ramp_4", "northspan_approach"]
		# The ground hides the underside of an at-grade slab. Interior vertical
		# faces between the walk, kerbstone and asphalt are hidden at every grade.
		if not deck and a.n.y < -.65 and b.n.y < -.65 and c.n.y < -.65:
			continue
		var p := (a.p + b.p + c.p) / 3.0
		if deck and gaps >= 8 and (p.y < -1.50 or name == "Petrol blue steel" and p.y < -.85):
			var bents := [15.0] if id == "northspan_approach" else [12.0, 36.0, 60.0]
			var omit := false
			for bent in bents.size():
				if gaps & (8 << bent) and absf(p.x - float(bents[bent])) <= 1.01:
					omit = true
			if omit:
				continue
		if form == "corner" and (p.x < -.0001 or p.z < -.0001):
			continue
		if form == "back" and p.z > -.0001:
			continue
		if form == "path" and p.z < first.x + .279:
			continue
		var on_b := (form == "corner" and p.z > p.x) or (form == "back" and p.x > 0)
		var lanes := lane_b if on_b else lane_a
		var pavement := walk_b if on_b else walk_a
		var dim := second if on_b else first
		var u := p.x if on_b and form == "corner" else p.z
		var axial := p.z if on_b and form == "corner" else p.x
		if form == "back":
			axial = absf(axial)
		# Adjacent pieces share their ports. The imported vertical caps would be
		# internal coplanar walls across a traversable surface.
		var end_x := xs[-1] if form not in ["back", "corner"] else float(Parts.PARTS[id].ports[0].at[0])
		if _port_face(a.p, b.p, c.p, end_x):
			continue
		if not deck and form in ["run", "path"]:
			if name == ASPHALT and pavement and maxf(a.n.y, maxf(b.n.y, c.n.y)) < .1:
				continue
			if name == Profile.SIDEWALK and absf(absf(p.z) - dim.x - .28) < .02 and a.n.y < .1:
				continue
			if name == Profile.CURB and absf(absf(p.z) - dim.x - .28) < .02 and a.n.y < .1:
				continue
		if name == YELLOW and gaps & 4:
			continue
		if form == "run" and (gaps & (1 if u < 0 else 2)) and absf(u) > dim.x - .70:
			# Remove the kerb, markings and slab end wall at a slip-road mouth.
			# Narrow asphalt triangles from the bendable GLB still carry the traffic surface.
			if name != ASPHALT or maxf(a.n.y, maxf(b.n.y, c.n.y)) < .1:
				continue
		if form in ["run", "path"] and id != "avenue_ramp_4" and id != "northspan_approach" and maxf(a.p.y, maxf(b.p.y, c.p.y)) < -.01:
			continue
		if form != "path" and not pavement and name in [Profile.SIDEWALK, Profile.CURB, JOINT, "Ochre tactile pavers"]:
			continue
		if lanes <= 1 and name == YELLOW:
			continue
		if lanes == 0 and form != "path" and name not in [ASPHALT]:
			continue
		var finish := Profile.material(Profile.SIDEWALK) as StandardMaterial3D if name == ASPHALT and lanes == 0 else mat
		var key := _finish(finish, finishes)
		if not groups.has(key):
			groups[key] = Surface.new()
		var group: Surface = groups[key]
		var tint := finish.albedo_color
		tint.a = finish.roughness
		var solid := name in SOLIDS
		var distant := name != JOINT
		if name in ["Ochre tactile pavers", "Storm drain iron", "Inset drain shadow"]:
			distant = absf((b.p - a.p).cross(c.p - a.p).y) > .065
		var dash := name == WHITE and (dim.x > 7.0) and absf(absf(u) - 3.54) < .10 and (
				form == "run" or axial > dim.x + 8.2)
		if dash and lanes < 4:
			continue
		if dash and lanes == 6:
			for fraction: float in [1.0 / 3.0, 2.0 / 3.0]:
				var shifted: Array[Vertex] = []
				for v: Vertex in [a, b, c]:
					var copy := v.between(v, 0)
					var offset := signf(u) * (dim.x * fraction - 3.54)
					if on_b:
						copy.p.x += offset
					else:
						copy.p.z += offset
					copy.p.y += .055 * (3.54 / dim.x - fraction)
					shifted.append(copy)
				_cut_triangle(shifted, group, tint, finish.metallic, false, true)
			continue
		_cut_triangle([a, b, c], group, tint, finish.metallic, solid, distant)


func _port_face(a: Vector3, b: Vector3, c: Vector3, end: float) -> bool:
	if absf(a.x - b.x) < .00004 and absf(a.x - c.x) < .00004:
		if form == "bulb":
			return absf(a.x - xs[0]) < .0001
		if absf(a.x - end) < .0001 or (form == "back" and absf(a.x + end) < .0001):
			return true
		if form in ["run", "path"] and absf(a.x) < .0001:
			return true
	return form == "corner" and absf(a.z - end) < .0001 and absf(b.z - end) < .0001 and absf(c.z - end) < .0001


static func _finish(original: StandardMaterial3D, finishes: Dictionary) -> String:
	var textured := original.albedo_texture != null
	var key := ("concrete" if original.normal_enabled else original.resource_name) if textured else "plain"
	if not finishes.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = FIT_SHADER
		mat.resource_name = "Northspan " + key
		if textured:
			mat.set_shader_parameter("textured", true)
			mat.set_shader_parameter("finish_map", original.albedo_texture)
			if original.normal_enabled:
				mat.set_shader_parameter("relief_map", original.normal_texture)
				mat.set_shader_parameter("normal_strength", original.normal_scale)
		finishes[key] = mat
	return key


func _parameterize(v: Vertex) -> void:
	var phi := 0.0
	if form == "corner":
		phi = rotation * PI * .5
		v.p = v.p.rotated(Vector3.UP, phi)
	elif absf(radius) > .001:
		phi = atan2(v.p.x / radius, 1.0 - v.p.z / radius)
		var u := radius * (1.0 - Vector2(v.p.x / radius, 1.0 - v.p.z / radius).length())
		v.p = Vector3(phi * radius, v.p.y, u)
	elif id == "avenue_ramp_4":
		var s := clampf(v.p.x - 4.0, 0.0, 64.0)
		var grade := s - 6.0
		if s < 12.0:
			grade = s * s / 24.0
		elif s > 52.0:
			grade = 52.0 - (64.0 - s) * (64.0 - s) / 24.0
		v.p.y -= grade * (4.0 / 52.0)
	if not is_zero_approx(phi):
		v.n = v.n.rotated(Vector3.UP, phi)
		v.tangent = v.tangent.rotated(Vector3.UP, phi)


static func _cell(axis: PackedFloat32Array, value: float) -> int:
	return clampi(axis.bsearch(value, false) - 1, 0, axis.size() - 2)


func _cut_triangle(poly: Array, out: Surface, tint: Color, metal: float, solid: bool, distant: bool) -> void:
	var p: Vector3 = poly[0].p
	var q: Vector3 = poly[1].p
	var r: Vector3 = poly[2].p
	var lo := p.min(q).min(r)
	var hi := p.max(q).max(r)
	var i0 := _cell(xs, lo.x + .00002)
	var i1 := maxi(i0, _cell(xs, hi.x - .00002))
	var j0 := _cell(zs, lo.z + .00002)
	var j1 := maxi(j0, _cell(zs, hi.z - .00002))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var region := poly
			if i != i0: region = _clip(region, 1, 0, -xs[i])
			if i != i1: region = _clip(region, -1, 0, xs[i + 1])
			if j != j0: region = _clip(region, 0, 1, -zs[j])
			if j != j1: region = _clip(region, 0, -1, zs[j + 1])
			if region.size() < 3: continue
			var wx := 1.0 / (xs[i + 1] - xs[i])
			var wz := 1.0 / (zs[j + 1] - zs[j])
			var d := 1.0 + xs[i] * wx + zs[j] * wz
			for sign_i: int in [1, -1]:
				var part := _clip(region, -sign_i * wx, -sign_i * wz, sign_i * d)
				if part.size() >= 3:
					_polygon(part, i, j, sign_i, out, tint, metal, solid, distant)


static func _clip(poly: Array, x: float, z: float, d: float) -> Array:
	if poly.is_empty():
		return poly
	var result := []
	var a: Vertex = poly.back()
	var da := a.p.x * x + a.p.z * z + d
	for b: Vertex in poly:
		var db := b.p.x * x + b.p.z * z + d
		if (da < -.000001) != (db < -.000001):
			result.append(a.between(b, clampf(da / (da - db), 0, 1)))
		if db >= -.000001:
			result.append(b)
		a = b
		da = db
	return result


func _polygon(poly: Array, i: int, j: int, side: int, out: Surface, tint: Color, metal: float, solid: bool, distant: bool) -> void:
	var corner_x := i + (1 if side < 0 else 0)
	var corner_z := j + (1 if side < 0 else 0)
	var corner := corner_x + corner_z * xs.size()
	var anchor := Vector2(corner, side * (1.0 + metal))
	var visible := PackedInt32Array()
	var physical := PackedInt32Array()
	for v: Vertex in poly:
		var p := Vector3((v.p.x - xs[corner_x]) / (xs[i + 1] - xs[i]) * side, v.p.y,
				(v.p.z - zs[corner_z]) / (zs[j + 1] - zs[j]) * side)
		visible.append(out.vertex(v, p, anchor, tint))
		if solid:
			var packed := side * (corner + 1)
			var key := [packed, p]
			if not _weld.has(key):
				_weld[key] = solid_vertices.size()
				solid_vertices.append(p)
				solid_controls.append(packed)
			physical.append(_weld[key])
	for n in range(1, poly.size() - 1):
		var a: Vector3 = poly[0].p
		if (poly[n].p - a).cross(poly[n + 1].p - a).length_squared() < .00000000000001:
			continue
		var face := PackedInt32Array([visible[0], visible[n], visible[n + 1]])
		out.indices.append_array(face)
		if distant:
			out.far_indices.append_array(face)
		if solid:
			solid_indices.append_array(PackedInt32Array([physical[0], physical[n], physical[n + 1]]))
		triangles += 1

extends RefCounted

const ORIGIN := Vector3(-1890.0, 100.0, 250.0)
const GRADE := ORIGIN.y - 0.06
const BED := ORIGIN.y - 8.0
const GATE := Vector2(ORIGIN.x, ORIGIN.z + 40.0)
# The outer collar replaces whole 10 m terrain cells. The cut follows the
# basement wall exactly, independently of the resolution of the hillside.
const COLLAR := Rect2(-1920.0, 230.0, 60.0, 40.0)
const PIT := Rect2(ORIGIN.x - 28.0, ORIGIN.z - 12.0, 56.0, 27.0)
const PAD := Rect2(-1940.0, 202.0, 100.0, 107.0)
const BLEND := 22.0


static func garage_bay() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), ORIGIN + Vector3(-20.8, 0.01, 2.2))


static func grade_at(x: float, z: float, natural: float) -> float:
	var dx := maxf(maxf(PAD.position.x - x, x - PAD.end.x), 0.0)
	var dz := maxf(maxf(PAD.position.y - z, z - PAD.end.y), 0.0)
	return lerpf(GRADE, natural, smoothstep(0.0, BLEND, Vector2(dx, dz).length()))


static func build_cut(parent: Node3D, material: ShaderMaterial, ground_color: Callable) -> int:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var xs := [COLLAR.position.x, PIT.position.x, PIT.end.x, COLLAR.end.x]
	var zs := [COLLAR.position.y, PIT.position.y, PIT.end.y, COLLAR.end.y]
	for row in 3:
		for column in 3:
			var y := BED if (column == 1 and row == 1) else GRADE
			_quad(st, Vector3(xs[column], y, zs[row]), Vector3(xs[column + 1], y, zs[row]),
					Vector3(xs[column + 1], y, zs[row + 1]), Vector3(xs[column], y, zs[row + 1]), ground_color)
	var rim := [Vector3(xs[1], GRADE, zs[1]), Vector3(xs[2], GRADE, zs[1]),
			Vector3(xs[2], GRADE, zs[2]), Vector3(xs[1], GRADE, zs[2])]
	for i in 4:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % 4]
		_quad(st, a, b, Vector3(b.x, BED, b.z), Vector3(a.x, BED, a.z), ground_color)
	st.index()
	var earth := MeshInstance3D.new()
	earth.name = "GarzaExcavation"
	earth.mesh = st.commit()
	parent.add_child(earth)
	earth.create_trimesh_collision()
	return 26


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color_at: Callable) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c, a, c, d]:
		st.set_color(color_at.call(point.x, point.z, point.y))
		st.set_normal(normal)
		st.add_vertex(point)

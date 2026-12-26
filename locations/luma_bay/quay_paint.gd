extends Node3D

## Working quays use paint on real paving. Each rectangle is only the extent
## of a marking stencil, in the local metre coordinates of the named GLB.
## Clip to the actual hardstanding, including diagonals and shared edges.
const Paint := preload("res://locations/luma_bay/quay_paint.gdshader")
const Paving := preload("res://scripts/world/paving_patch.gd")
const NAME := "QuayPaint"
const CELL := 128.0
const LIFT := .012
const STENCILS := {
	"marlin_gantry": [0, Rect2(-28.2, -17.24, 33.3, 34.48)],
	"intermodal_stack": [1, Rect2(-7.12, -3.68, 14.24, 7.36)],
	"balsa_freight_shed": [2, Rect2(-21.36, -20.79, 29.82, 8.75)],
	"frostline_cold_store": [3, Rect2(-12.82, -18.93, 22.14, 6.49)],
	"pelago_boatyard": [4, Rect2(-10.22, -21.65, 20.44, 9.55)],
}
var _last: Array = []
var _paint := ShaderMaterial.new()


class Batch:
	var points := PackedVector3Array()
	var metres := PackedVector2Array()
	var codes := PackedVector2Array()

	func clip(pose: Transform3D, panel: PackedVector2Array, surface: Dictionary, code: Vector2) -> void:
		var ring: PackedVector3Array = (pose.affine_inverse() * surface.pose) * (surface.ring as PackedVector3Array)
		for p in ring:
			if absf(p.y) > .002:
				return
		for patch in Geometry2D.intersect_polygons(panel, Paving._project(ring)):
			if Geometry2D.is_polygon_clockwise(patch):
				patch.reverse()
			for i in Geometry2D.triangulate_polygon(patch):
				var uv: Vector2 = patch[i]
				points.append(pose * Vector3(uv.x, 0, uv.y) + Vector3.UP * LIFT)
				metres.append(uv)
				codes.append(code)

	func draw(material: Material) -> MeshInstance3D:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		var up := PackedVector3Array()
		up.resize(points.size())
		up.fill(Vector3.UP)
		data[Mesh.ARRAY_NORMAL] = up
		data[Mesh.ARRAY_TEX_UV] = metres
		data[Mesh.ARRAY_TEX_UV2] = codes
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		mesh.surface_set_material(0, material)
		var decal := MeshInstance3D.new()
		decal.mesh = mesh
		decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decal.visibility_range_end = 490.0
		return decal


static func refresh(ground: Node3D, plan: RefCounted) -> void:
	var layer = ground.get_node_or_null(^"QuayPaint")
	if not plan.presentation.get("quay_markings", false):
		if layer:
			layer.free()
		return
	if not layer:
		layer = new()
		layer.name = NAME
		layer.position = -ground.position
		ground.add_child(layer)
	layer._update(plan)


static func export_paint(root: Node3D, plan: RefCounted) -> void:
	if not plan.presentation.get("quay_markings", false):
		return
	var layer := new()
	layer._update(plan)
	if layer.get_child_count():
		var ink := Node3D.new()
		ink.name = NAME
		root.add_child(ink)
		ink.owner = root
		for batch in layer.get_children():
			layer.remove_child(batch)
			ink.add_child(batch)
			batch.owner = root
	layer.free()


func _update(plan: RefCounted) -> void:
	var signature := [plan.get_instance_id(), plan.surface_revision]
	var anchors := []
	for i in plan.matching_indices(STENCILS):
		var row: Dictionary = plan.objects[i]
		var pose: Transform3D = row.pose
		pose = pose.scaled_local(Vector3.ONE * float(row.get("scale", 1.0)))
		anchors.append([row.id, pose])
	signature.append(anchors)
	if signature == _last:
		return
	_last = signature
	for batch in get_children():
		batch.free()
	if anchors.is_empty():
		return
	_paint.shader = Paint
	var groups := {}
	var regions := {}
	var slot := 0
	for anchor: Array in anchors:
		var pose: Transform3D = anchor[1]
		var stencil: Array = STENCILS[anchor[0]]
		if anchor[0] == "intermodal_stack":
			slot = slot % 99 + 1
		var r: Rect2 = stencil[1]
		var panel := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var key := Vector2i((Paving.xz(pose.origin) / CELL).floor())
		if not groups.has(key):
			groups[key] = Batch.new()
		var code := Vector2(stencil[0], slot)
		var bounds := Rect2(pose.origin.x, pose.origin.z, 0, 0)
		for p in panel:
			bounds = bounds.expand(Paving.xz(pose * Vector3(p.x, 0, p.y)))
		var low := Vector2i((bounds.position / CELL).floor())
		var high := Vector2i((bounds.end / CELL).floor())
		var mark := [pose, panel, bounds, groups[key], code]
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				regions.get_or_add(Vector2i(x, z), []).append(mark)

	# Process an anchor exactly once even when both the slab and its paint
	# cross a cell boundary. Both rectangles include that first shared cell.
	for patch: Dictionary in plan.surfaces:
		if patch.id != "concrete" and patch.id != "asphalt":
			continue
		var aabb: AABB = patch.pose * (patch.bounds as AABB)
		var area := Rect2(Paving.xz(aabb.position), Paving.xz(aabb.size))
		var low := Vector2i((area.position / CELL).floor())
		var high := Vector2i((area.end / CELL).floor())
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				var key := Vector2i(x, z)
				if not regions.has(key):
					continue
				for mark: Array in regions[key]:
					var bounds: Rect2 = mark[2]
					if not bounds.intersects(area) or Vector2i((area.position.max(bounds.position) / CELL).floor()) != key:
						continue
					var batch: Batch = mark[3]
					batch.clip(mark[0], mark[1], patch, mark[4])
	for key: Vector2i in groups:
		var batch: Batch = groups[key]
		if not batch.points.is_empty():
			var node := batch.draw(_paint)
			node.name = "Apron_%d_%d" % [key.x, key.y]
			add_child(node)

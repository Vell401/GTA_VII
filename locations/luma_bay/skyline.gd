extends Node3D

## A distant silhouette for the unbuilt neighbourhoods around Centro. This
## lives beside the terrain, outside EditableCity, its collision and exports.
const Document := preload("res://tools/city_editor/document.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const FINISH := preload("res://locations/luma_bay/skyline.gdshader")
const CENTRO := Rect2(-260, -363, 591, 571)
const PITCH := 42.0
const GRID := Rect2i(-45, -41, 77, 54)
const SECTOR := 14.0
const STUCCO := [Color("#c1ab94"), Color("#d3cec1"), Color("#98a09c"), Color("#9b5b40"),
		Color("#b77b64"), Color("#beb7ac"), Color("#748c92"), Color("#d5c7a6")]
const LEAVES := [Color("#668340"), Color("#566b32"), Color("#6a7c43"), Color("#456654"),
		Color("#475b30"), Color("#83944c")]

var _field: Terrain
var _revisions: Vector3i
var _lots := {}
var _sectors := {}
var _walls := BoxMesh.new()
var _crowns := _canopy()
var _rng := RandomNumberGenerator.new()


class Batch:
	var poses: Array[Transform3D] = []
	var colors := PackedColorArray()
	var details := PackedColorArray()

	func add(lot: Transform3D, at: Vector3, size: Vector3, paint: Color, floors := 0, style := 0.0) -> void:
		poses.append(lot.translated_local(at).scaled_local(size))
		colors.append(paint)
		# Normalised parcel centre remains the same on every part of a building.
		details.append(Color(lot.origin.x / 4096.0 + 0.5, lot.origin.z / 4096.0 + 0.5, floors / 16.0, style))

	func submit(root: Node3D, mesh: Mesh, shadows: bool) -> void:
		if poses.is_empty():
			return
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_colors = true
		instances.use_custom_data = true
		instances.mesh = mesh
		instances.instance_count = poses.size()
		for i in poses.size():
			instances.set_instance_transform(i, poses[i])
			instances.set_instance_color(i, colors[i])
			instances.set_instance_custom_data(i, details[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = instances
		if not shadows:
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		# Include the half diagonal of a sector beyond the far fade. The
		# island overview can cull whole batches before vertex processing.
		group.visibility_range_end = 3500.0
		root.add_child(group)


static func refresh(ground: Ground, plan: Document) -> void:
	var layer = ground.get_node_or_null("CentroSkyline")
	if ground._field.island.is_empty() or not plan.presentation.get("districts", []).any(
			func(d: Dictionary) -> bool: return d.name == "Сентро" and CENTRO.has_point(Vector2(d.at[0], d.at[1]))):
		if layer:
			layer.free()
		return
	if not layer:
		layer = new()
		layer.name = "CentroSkyline"
		ground.add_child(layer)
	layer._update_lots(ground._field, plan)


func _init() -> void:
	var finish := ShaderMaterial.new()
	finish.shader = FINISH
	_walls.material = finish
	_crowns.surface_set_material(0, finish)


## Three crossed leaf cards with bent normals. The shader trims a different
## branching silhouette on each card. Twelve triangles including back faces.
static func _canopy() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]
	for plane in 3:
		var across := Vector3.RIGHT.rotated(Vector3.UP, PI * plane / 3.0)
		for i: int in [0, 1, 2, 1, 3, 2, 2, 1, 0, 2, 3, 1]:
			var uv: Vector2 = corners[i]
			var point := across * (uv.x - 0.5) + Vector3.UP * (0.5 - uv.y)
			surface.set_normal((point + Vector3.UP * 0.23).normalized())
			surface.set_uv(uv)
			surface.set_uv2(Vector2(plane, 0))
			surface.add_vertex(point)
	surface.index()
	return surface.commit()


func _update_lots(field: Terrain, plan: Document) -> void:
	var revisions := Vector3i(plan.object_revision, plan.surface_revision, plan.planting_revision)
	if _field == field and revisions == _revisions:
		return
	_revisions = revisions
	if _field != field:
		_field = field
		_survey(plan)
	var occupied := _reserved(plan)
	var sectors := {}
	for cell: Vector2i in _lots:
		if occupied.has(cell):
			continue
		var key := Vector2i((Vector2(cell) / SECTOR).floor())
		if not sectors.has(key):
			sectors[key] = {}
		sectors[key][cell] = _lots[cell]
	# A move in the built district usually changes no sector. New development
	# outside the district only replaces the batches touching those lots.
	for key: Vector2i in _sectors.keys():
		if sectors.get(key) != _sectors[key].lots:
			_sectors[key].node.free()
			_sectors.erase(key)
	for key: Vector2i in sectors:
		if _sectors.has(key):
			continue
		var block := Node3D.new()
		block.name = "Horizon_%d_%d" % [key.x, key.y]
		var buildings := Batch.new()
		var trees := Batch.new()
		for cell: Vector2i in sectors[key]:
			_dress(cell, _lots[cell], buildings, trees)
		# Only the four sectors directly bordering Centro need contact with
		# the ground in the shadow maps. Leave the distant slopes out.
		var shadows := key.x in [-1, 0] and key.y in [-1, 0]
		buildings.submit(block, _walls, shadows)
		trees.submit(block, _crowns, shadows)
		add_child(block)
		_sectors[key] = {"node": block, "lots": sectors[key]}


static func _reserved(plan: Document) -> Dictionary:
	var occupied := {}
	for kind: String in ["object", "surface"]:
		var count := plan.objects.size() if kind == "object" else plan.surfaces.size()
		for i in count:
			var bounds := plan.bounds_for(kind, i)
			_reserve(occupied, Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z))
	for row in plan.plantings:
		if row.get("erase", false):
			continue
		var area := Rect2(Terrain._xz(row.points[0]), Vector2.ZERO)
		for p: Array in row.points:
			area = area.expand(Terrain._xz(p))
		_reserve(occupied, area.grow(row.radius))
	return occupied


static func _reserve(occupied: Dictionary, area: Rect2) -> void:
	if CENTRO.encloses(area):
		return
	var lo := Vector2i((area.position / PITCH).floor()).max(GRID.position)
	var hi := Vector2i((area.end / PITCH).floor()).min(GRID.end - Vector2i.ONE)
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			occupied[Vector2i(x, z)] = true


func _survey(plan: Document) -> void:
	_lots.clear()
	# Inset the coast by a full lot radius so a corner never hangs out over
	# the beach. Only the land connected to Centro belongs to this view.
	var inland := PackedVector2Array()
	for ring: PackedVector2Array in Geometry2D.offset_polygon(_field.island, -PITCH * 0.5, Geometry2D.JOIN_MITER):
		if Geometry2D.is_point_in_polygon(CENTRO.get_center(), ring):
			inland = ring
			break
	if inland.is_empty():
		return
	# The original island already indexes every centreline and sidewalk with
	# a 23 m margin. A narrower or disabled road brush needs its own index.
	var roads := _field.roads
	if roads.feather < 21.0 or plan.terrain.any(
			func(row: Dictionary) -> bool: return row.op == "roads" and not row.get("enabled", true)):
		roads = Terrain.RoadGrade.new(Terrain.TILE, {})
		roads.build(plan.layout, plan.harbor_poses(), true, 21.0)
	var core := CENTRO.grow(PITCH * 0.5)
	for z in range(GRID.position.y, GRID.end.y):
		for x in range(GRID.position.x, GRID.end.x):
			var p := (Vector2(x, z) + Vector2.ONE * 0.5) * PITCH
			if core.has_point(p) or not Geometry2D.is_point_in_polygon(p, inland):
				continue
			var gap := PITCH
			var yaw := 0.0
			for seg: Array in roads.by_tile.get(Vector2i((p / Terrain.TILE).floor()), []):
				var a: Vector2 = seg[0]
				var b: Vector2 = seg[1]
				var width: Vector2 = seg[3].max(seg[4])
				var curb := Geometry2D.get_closest_point_to_segment(p, a, b)
				var d := p.distance_to(curb) - maxf(width.x, width.y)
				if d < gap:
					gap = d
					yaw = atan2(curb.x - p.x, curb.y - p.y)
				if gap < 6.0:
					break
			if gap < 6.0:
				continue
			var y := _field.sample(p)
			if y > 48.0 or y < -0.5:
				continue
			# Keep the northern rock formations intact. Groves can follow a
			# slope but a block needs enough level ground for its foundation.
			var level := y
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				var edge := _field.sample(p + side * 16.0)
				level = minf(level, edge)
				if absf(edge - y) > 2.3:
					gap = minf(gap, 15.0)
			# One record per lot for the sector comparison. Beyond the safe
			# radius we only use the road direction to align the street wall.
			_lots[Vector2i(x, z)] = Vector3(level, gap, yaw)


func _dress(cell: Vector2i, site: Vector3, buildings: Batch, trees: Batch) -> void:
	_rng.seed = hash(Vector3i(cell.x, 714, cell.y))
	var p := (Vector2(cell) + Vector2.ONE * 0.5) * PITCH
	var urban := 1.0 - smoothstep(410.0, 1640.0, p.length())
	var built := site.y >= 20.0 and site.x < 34.0 and _rng.randf() < lerpf(0.26, 0.93, urban)
	var yaw := site.z if site.y < PITCH else _rng.randf_range(-0.09, 0.09)
	var lot := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, site.x, p.y))
	if built:
		var color: Color = STUCCO[_rng.randi_range(0, STUCCO.size() - 1)]
		var style := _rng.randf()
		var floors := _rng.randi_range(2, 4) + roundi(urban * _rng.randf_range(0.0, 5.0))
		var width := _rng.randf_range(19.0, 29.0)
		var depth := _rng.randf_range(14.0, 21.0)
		var height := floors * 3.35 + 0.8
		buildings.add(lot, Vector3(0, height * 0.5 - 0.4, -2.0), Vector3(width, height, depth), color, floors, style)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		if _rng.randf() < 0.68:
			var wing := maxi(1, floors - _rng.randi_range(1, 3))
			buildings.add(lot, Vector3(width * side * 0.23, wing * 1.675 - 0.15, depth * 0.5),
					Vector3(width * 0.50, wing * 3.35 + 0.4, 7.0), color.darkened(0.09), wing, style)
		if _rng.randf() < 0.73:
			buildings.add(lot, Vector3(-width * side * 0.16, height + 0.45, -2.0),
					Vector3(width * 0.39, 2.0, depth * 0.42), color.lightened(0.09), 1, style)
	elif _rng.randf() > 0.74:
		return
	# At this distance a group of crowns is only a few pixels high.
	var count := _rng.randi_range(2, 3) if built else _rng.randi_range(3, 5)
	var room := minf(site.y, PITCH * 0.5) - 0.25
	for i in count:
		var size := minf(_rng.randf_range(4.0, 7.3), room * 0.65)
		var offset := Vector2.RIGHT.rotated(_rng.randf_range(0, TAU)) * _rng.randf_range(0.0, minf(12.0, room - size))
		if built:
			offset = Vector2(lerpf(-9.0, 9.0, float(i) / (count - 1)), _rng.randf_range(12.0, 14.0))
			size = minf(size, room - offset.length())
		var base := lot * Vector3(offset.x, 0, offset.y)
		var height := size * _rng.randf_range(1.46, 2.4)
		var tint: Color = LEAVES[_rng.randi_range(0, LEAVES.size() - 1)]
		trees.add(lot, Vector3(offset.x, _field.sample(Vector2(base.x, base.z)) - site.x + height * 0.44, offset.y),
				Vector3(size * 2.0, height, size * 1.88), tint, 0, _rng.randf())

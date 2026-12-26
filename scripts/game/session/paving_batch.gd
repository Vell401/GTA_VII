extends RefCounted

## A play-world batch keeps the original 96 m walking meshes separate even
## when Forward+ can draw several cells together. The editor owns its slabs.
const Document := preload("res://tools/city_editor/document.gd")
const Paving := Document.Paving
const DROP := Vector3.DOWN * Paving.DEPTH
const CHUNK := 48

var style: String
var cells := {}
var faces := {}
var surface: SurfaceTool


static func build(plan: Document, content: Node3D, paving: Array[Dictionary], paths: Array[Dictionary],
		nodes: Array[Node3D], side: float, span: int) -> void:
	var plots := {}
	var independent := {}
	var wear: Array[AABB] = []
	for path in paths:
		wear.append(path.pose * path.bounds)
	for i in paving.size():
		var row := paving[i]
		var pose: Transform3D = row.pose
		if row.id == Paving.Styles.TRAIL:
			continue
		var cell := Vector2i(floori(pose.origin.x / side), floori(pose.origin.z / side))
		# A rotation acts on already packed normals. Keep that entire
		# material group on the usual path, including any adjacent cells.
		if pose.basis != Basis.IDENTITY or row.has("scale"):
			independent.get_or_add((Vector2(cell) / span).floor(), {})[row.id] = true
			continue
		if Paving.Styles.is_lawn(row.id) and not wear.is_empty():
			var bounds: AABB = pose * row.bounds
			if wear.any(bounds.grow(Paving.LawnSurface.Wear.HEIGHT_LIMIT).intersects):
				continue
		plots.get_or_add(cell, {}).get_or_add(row.id, []).append(i)

	var regions := {}
	var merged := PackedByteArray()
	merged.resize(paving.size())
	for cell: Vector2i in plots:
		var region := (Vector2(cell) / span).floor()
		var materials: Dictionary = regions.get_or_add(region, {})
		var origin := Vector3(cell.x * side, 0.0, cell.y * side)
		for id: String in plots[cell]:
			var indices: Array = plots[cell][id]
			if indices.size() < 2 or independent.get(region, {}).has(id):
				continue
			if not materials.has(id):
				var batch := new()
				batch.style = id
				materials[id] = batch
			var records := []
			for index: int in indices:
				records.append(paving[index])
				merged[index] = 1
			materials[id].cells[origin] = records

	# Preserve document indices. A plain floor needs no per-plot node.
	# Grass still needs its recipe and local parent for the streamed shoots.
	nodes.resize(paving.size())
	for i in paving.size():
		var row := paving[i]
		if not merged[i]:
			nodes[i] = plan._instantiate("surface", i, row, paths)
		elif Paving.Styles.is_lawn(row.id):
			var lawn := Paving.LawnSurface.new()
			lawn.name = Document._node_name("surface", row.id, i)
			lawn.configure(row, [])
			lawn.transform = row.pose
			nodes[i] = lawn
		if nodes[i]:
			content.add_child(nodes[i])
	var batches := []
	for materials: Dictionary in regions.values():
		batches.append_array(materials.values())
	_install(content, batches)


static func _install(content: Node3D, batches: Array) -> void:
	# Leave nodes, materials and rendering resources to the caller. Workers
	# prepare the next chunk of triangles while the main thread uploads one.
	var workers := 1
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		var limit := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
		workers = clampi(OS.get_processor_count() if limit < 0 else limit, 1, 6)
	var ready := []
	for first in range(0, batches.size(), CHUNK):
		var pending := batches.slice(first, first + CHUNK)
		var group := -1
		if workers > 1 and pending.size() >= 8:
			var fill := func(i: int) -> void: pending[i]._fill()
			group = WorkerThreadPool.add_group_task(fill, pending.size(), workers)
		else:
			for batch in pending:
				batch._fill()
		for batch in ready:
			batch._attach(content)
		if group >= 0:
			WorkerThreadPool.wait_for_group_task_completion(group)
		ready = pending
	for batch in ready:
		batch._attach(content)


func _fill() -> void:
	var combined := cells.size() > 1
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for origin: Vector3 in cells:
		var floor_faces: Array[PackedVector3Array] = []
		for row: Dictionary in cells[origin]:
			var ring: PackedVector3Array = row.ring
			var offset: Vector3 = row.pose.origin - origin
			var corners := PackedVector3Array()
			for index: int in row.indices:
				corners.append(ring[index])
			for i in ring.size():
				var a := ring[i]
				var b := ring[(i + 1) % ring.size()]
				corners.append_array([a, b + DROP, b, a, a + DROP, b + DROP])
			for i in range(0, corners.size(), 3):
				var a := corners[i]
				surface.set_normal((corners[i + 2] - a).cross(corners[i + 1] - a).normalized())
				for j in 3:
					var p := corners[i + j]
					surface.set_uv(Vector2(p.x, p.z))
					var local := p + offset
					surface.add_vertex(local + origin if combined else local)
			# Match Paving.mesh_for in each slab's own coordinates. Baking
			# a whole cell into one shape can lose ray hits on shared edges.
			var shape := TriangleMesh.new()
			shape.create_from_faces(corners)
			floor_faces.append(shape.get_faces())
		faces[origin] = floor_faces
	surface.index()


func _attach(content: Node3D) -> void:
	# Keep both normal packing passes of Paving.mesh_for + append_from.
	# A single pass alters highlights on sloped edges and vertical faces.
	var packed := SurfaceTool.new()
	packed.append_from(surface.commit(), 0, Transform3D.IDENTITY)
	surface = null
	var batch := MeshInstance3D.new()
	batch.mesh = packed.commit()
	if cells.size() == 1:
		batch.position = cells.keys()[0]
	batch.material_override = Paving.Styles.material_for(style)
	for origin: Vector3 in faces:
		var body := StaticBody3D.new()
		body.name = "WalkableSurface"
		# Cancel the render origin once. Each shape then uses its original
		# pose without subtracting and adding the cell position again.
		body.position = -batch.position
		body.set_meta(&"footing", style)
		body.collision_mask = 0
		var slabs: Array[PackedVector3Array] = faces[origin]
		var rows: Array = cells[origin]
		for i in slabs.size():
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(slabs[i])
			var owner := body.create_shape_owner(body)
			body.shape_owner_set_transform(owner, rows[i].pose)
			body.shape_owner_add_shape(owner, shape)
		batch.add_child(body)
	faces.clear()
	content.add_child(batch)

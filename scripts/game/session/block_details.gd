extends Node3D

## A playable placement keeps its identity and world collision even when the
## camera is elsewhere. Only the close meshes and their shadow passes travel
## with the camera. The editor and exported scenes keep the original GLBs.
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Lod := preload("res://scripts/game/session/building_lod.gd")
const CELL := 96.0
const LEAD := 72.0
const HOLD := 96.0
const STEP := 16.0
const FRAME_US := 1400
const MIN_RELEASE := 4
const MIN_OBJECTS := 2048
# Marina's light pool reaches 195 m. Keep the fixture beyond this range,
# including the approach side of its visibility hysteresis.
const LIT_DISTANCE := 264.0

class Model:
	var id: String
	var prop: bool
	var mesh: ArrayMesh
	var facade: PackedScene
	var mesh_pose: Transform3D
	var body_pose: Transform3D
	var body_name: StringName
	var shapes: Array[Shape3D] = []
	var poses: Array[Transform3D] = []
	var distant: ArrayMesh
	var paint: Dictionary
	var radius: float
	var extent: Vector3
	var offset: float
	var layers: int
	var shadow: int
	var gi: int
	var lamp := false

	# Only a plain, static catalog entry can take the shortcut. Scripts,
	# animated or multipart meshes, custom collision and lights stay intact.
	func read(root: Node3D, lod: Lod) -> bool:
		if root.get_script() or root.get_class() != "Node3D" or not root.visible:
			return false
		var part: MeshInstance3D
		var body: StaticBody3D
		for child in root.get_children():
			if child is MeshInstance3D and not part:
				part = child
			elif child is StaticBody3D and not body:
				body = child
			elif child is Marker3D and id == "marina_streetlamp" and child.name == &"MarinaLens":
				lamp = true
			else:
				return false
		if not part or part.get_script() or not part.visible or not part.mesh is ArrayMesh \
				or part.material_override or part.material_overlay or part.visibility_range_end > 0.0:
			return false
		if part.get_child_count():
			if body or part.get_child_count() != 1 or not part.get_child(0) is StaticBody3D:
				return false
			body = part.get_child(0)
		if not body or body.get_script() or body.collision_layer != 1 or body.collision_mask != 1 \
				or body.physics_material_override or not body.get_groups().is_empty() or body.has_meta(&"footing") \
				or body.get_child_count() == 0 or body.get_shape_owners().size() != body.get_child_count():
			return false
		for node in body.get_children():
			var shape := node as CollisionShape3D
			if not shape or shape.disabled or not shape.shape or shape.get_script() or shape.get_child_count():
				return false
			shapes.append(shape.shape)
			poses.append(shape.transform)
		body_pose = part.transform * body.transform if body.get_parent() == part else body.transform
		body_name = body.name
		mesh = part.mesh
		mesh_pose = part.transform
		var bounds := mesh.get_aabb()
		radius = bounds.size.length() * .5
		extent = bounds.size * mesh_pose.basis.get_scale()
		offset = (mesh_pose * bounds.get_center()).length()
		layers = part.layers
		if prop:
			lod.attach_prop(root)
		else:
			# Preserve the exact mesh node, including its painted surfaces.
			# The anchor already owns all collision. Keep it out of the
			# template before LOD links and dynamic lights are attached.
			if body.get_parent() == part:
				body.free()
			facade = PackedScene.new()
			if facade.pack(part) != OK:
				return false
			lod.attach(root)
		var far := root.get_node_or_null(^"DistantProp" if prop else ^"DistantBuilding") as MeshInstance3D
		if not far or not far.mesh is ArrayMesh:
			return false
		distant = far.mesh
		shadow = far.cast_shadow
		gi = far.gi_mode
		paint = part.get_meta(&"_facade_paint", {})
		return true

	func collision() -> StaticBody3D:
		var body := StaticBody3D.new()
		body.name = body_name
		body.transform = body_pose
		for i in shapes.size():
			var slot := body.create_shape_owner(body)
			body.shape_owner_set_transform(slot, poses[i])
			body.shape_owner_add_shape(slot, shapes[i])
		return body

	func far_mesh(end: float, margin := 0.0) -> MeshInstance3D:
		var part := MeshInstance3D.new()
		part.name = &"DistantProp" if prop else &"DistantBuilding"
		part.mesh = distant
		part.transform = mesh_pose
		part.layers = layers
		part.cast_shadow = shadow
		part.gi_mode = gi
		if end > 0.0:
			part.visibility_range_end = end
			part.visibility_range_end_margin = margin
		if not paint.is_empty():
			part.set_meta(&"_facade_paint", paint)
			Lod._tint_walls(part, paint.batch)
		return part


class Anchor extends Node3D:
	var model: Model
	var close: Node3D
	var window: Node3D
	var in_window_band := false
	var far: MeshInstance3D

	func clear_windows() -> void:
		if window:
			window.free()
			window = null


class Tile:
	var objects: Array[Anchor] = []
	var center: Vector2
	var reach := 0.0
	var count := 0
	var priority := 0.0
	var wanted := false
	var windows := false
	var urgent := false
	var bottom := INF
	var top := -INF

	func distance_squared(at: Vector3) -> float:
		var y := clampf(at.y, bottom, top)
		return at.distance_squared_to(Vector3(center.x, y, center.y))


var _models: Dictionary[String, Model] = {}
var _bands: Dictionary[Vector2i, Dictionary] = {}
var _active: Dictionary[Tile, bool] = {}
var _load: Array[Tile] = []
var _drop: Array[Tile] = []
var _catalog: Catalog
var _register_facade := Callable()
var _finishes: Lod.Finishes
var _lod: Lod
var _eye := Vector3.INF
var streamed := 0
# Count on request only. An interaction can free an active placement
# between two camera updates, while detaching a district keeps it resident.
var resident: int:
	get:
		var count := 0
		for tile in _active:
			if tile.windows:
				continue
			for i in tile.count:
				if is_instance_valid(tile.objects[i]):
					count += 1
		return count


func _init(catalog: Catalog, finishes: Lod.Finishes, lod: Lod) -> void:
	name = "BlockDetails"
	_catalog = catalog
	_finishes = finishes
	_lod = lod
	# Only catalogs with an occupied-window pass register facade roots.
	var source: GDScript = Catalog
	var windows: GDScript = source.get_script_constant_map().get(&"WindowLighting")
	if windows:
		_register_facade = Callable(windows, &"register")


func _read(id: String, coat: String, prop: bool, scenes: Dictionary[String, PackedScene]) -> Model:
	var root := _catalog.instantiate_object(id, false, scenes)
	if not root:
		return null
	var model := Model.new()
	model.id = id
	model.prop = prop
	# Picking and navigation may query bounds before a single near mesh exists.
	_catalog.bounds(id, root)
	var ok := (coat.is_empty() or _finishes.apply(root, id, coat)) and model.read(root, _lod)
	root.free()
	return model if ok else null


## Use the same cutoff for the permanent proxy and the loaded hierarchy.
## Tall items need more reach than a flat object with the same diagonal.
## Linked railings get extra distance so a long run stays continuous.
static func _prop_range(model: Model, factor: float) -> Vector2:
	var size := model.extent.length() * factor
	var lit := Catalog.Streetscape.Furniture.LOCAL_LIGHTS.has(model.id)
	if model.radius > 4.0 and (size > 4.0 or lit):
		return Vector2.ZERO
	if size >= 7.0:
		return Vector2(480.0, 32.0) * factor
	var linked: bool = Catalog.Furniture.MODELS[model.id].has("snap_x")
	var distance := maxf((44.0 if linked else 36.0) * size, 60.0 * model.extent.y * factor)
	if lit:
		distance = maxf(LIT_DISTANCE, distance)
	else:
		distance = clampf(distance, 80.0, maxf(85.0, size * 52.0))
	return Vector2(distance, clampf(distance * .09, 10.0, 24.0))


func place(row: Dictionary, pose: Transform3D, scenes: Dictionary[String, PackedScene]) -> Anchor:
	var id: String = row.id
	var coat: String = row.get("facade", "")
	var key := id + "/" + coat
	if not _models.has(key):
		var prop := Catalog.Furniture.MODELS.has(id)
		if not prop and _catalog.entry(id).get("group") != "architecture":
			_models[key] = null
		else:
			_models[key] = _read(id, coat, prop, scenes)
	var model := _models[key]
	if not model:
		return null
	var anchor := Anchor.new()
	anchor.model = model
	anchor.transform = pose
	anchor.add_child(model.collision())
	if model.lamp:
		var lamp := Marker3D.new()
		var spec: Dictionary = Catalog.Streetscape.Furniture.LOCAL_LIGHTS[id]
		lamp.name = "MarinaLens"
		lamp.position = spec.lens
		lamp.set_meta(&"fixture", "marina")
		lamp.set_meta(&"beam", (spec.beam as Vector3).normalized())
		lamp.add_to_group(&"road_kit_lamp", true)
		anchor.add_child(lamp)
	var factor := pose.basis.x.length()
	var reach := (Lod.PROP_DISTANCE + model.radius + 4.0) * factor
	var size := model.extent.length() * factor
	if not model.prop:
		# The evening pass of a tower can remain visible up to 850 m.
		var lights := minf(850.0, 510.0 + 6.0 * model.mesh.get_aabb().end.y)
		reach = (Lod.DISTANT_DISTANCE + model.radius + 18.0) * factor
		if _register_facade.is_valid() and lights > reach:
			_index(anchor, pose, lights + model.offset * factor, true)
		anchor.far = model.far_mesh(0.0)
	else:
		var limit := _prop_range(model, factor)
		if size <= 4.0 and not Catalog.Streetscape.Furniture.LOCAL_LIGHTS.has(id):
			reach = maxf(reach, limit.x + limit.y)
		else:
			anchor.far = model.far_mesh(limit.x, limit.y)
	if anchor.far:
		anchor.add_child(anchor.far)
	_index(anchor, pose, reach + model.offset * factor, false)
	streamed += 1
	return anchor


func _index(anchor: Anchor, pose: Transform3D, reach: float, windows: bool) -> void:
	var at := Vector2(pose.origin.x, pose.origin.z)
	var cell := Vector2i((at / CELL).floor())
	# Separate the near and window cursors even if they share a radius.
	var band := Vector2i(ceili((reach + LEAD + CELL * .71) / CELL), int(windows))
	if not _bands.has(band):
		_bands[band] = {}
	var grid := _bands[band]
	if not grid.has(cell):
		var tile := Tile.new()
		tile.windows = windows
		tile.center = (Vector2(cell) + Vector2(.5, .5)) * CELL
		grid[cell] = tile
	var group: Tile = grid[cell]
	group.reach = maxf(group.reach, reach + LEAD + group.center.distance_to(at))
	group.bottom = minf(group.bottom, pose.origin.y)
	group.top = maxf(group.top, pose.origin.y)
	group.objects.append(anchor)


## WindowLighting reads the authored panes, even on a paused clock.
## A hidden reference supplies their transform and shared mesh. The distant
## facade keeps drawing, without a second facade, signs or shadow caster.
func _mount_windows(anchor: Anchor) -> void:
	var entry := Node3D.new()
	entry.name = "FarWindows"
	var source := MeshInstance3D.new()
	source.hide()
	source.mesh = anchor.model.mesh
	source.layers = anchor.model.layers
	source.transform = anchor.model.mesh_pose
	source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	entry.add_child(source)
	_register_facade.call(entry)
	anchor.add_child(entry)
	anchor.window = entry


func _mount(anchor: Anchor, windows: bool) -> void:
	if windows:
		anchor.in_window_band = true
		if not anchor.close:
			_mount_windows(anchor)
		return
	anchor.clear_windows()
	var model := anchor.model
	var factor := anchor.basis.x.length()
	var visual := Node3D.new()
	var part: MeshInstance3D
	if model.prop:
		part = MeshInstance3D.new()
		part.transform = model.mesh_pose
		part.mesh = model.mesh
		part.layers = model.layers
		part.cast_shadow = model.shadow
		part.gi_mode = model.gi
		var limit := _prop_range(model, factor)
		part.visibility_range_end = limit.x
		part.visibility_range_end_margin = limit.y
	else:
		part = model.facade.instantiate() as MeshInstance3D
		if _register_facade.is_valid():
			_register_facade.call(visual)
	visual.name = "CloseDetail"
	visual.add_child(part)
	_lod.attach_prepared(part, model.prop, factor)
	anchor.add_child(visual)
	if anchor.far:
		anchor.far.hide()
	anchor.close = visual


func _unmount(anchor: Anchor, windows: bool) -> void:
	if windows:
		anchor.in_window_band = false
		anchor.clear_windows()
		return
	if anchor.far:
		anchor.far.show()
	anchor.close.free()
	anchor.close = null
	# Both queues can be interrupted. Keep the windows until their own
	# cursor reaches this building, even if a camera cut reverses a drop.
	if anchor.in_window_band:
		_mount_windows(anchor)


func _refresh(pos: Vector3) -> void:
	_eye = pos
	_load.clear()
	_drop.clear()
	var center := Vector2i((Vector2(pos.x, pos.z) / CELL).floor())
	for level in _bands:
		var band := level.x
		var grid := _bands[level]
		var width := band * 2 + 1
		# A few very large placements may share a huge search radius.
		# In that case enumerate the populated cells, not the empty square.
		if grid.size() <= width * width:
			for tile: Tile in grid.values():
				if not _active.has(tile) and tile.distance_squared(pos) <= tile.reach * tile.reach:
					_active[tile] = true
			continue
		for x in range(center.x - band, center.x + band + 1):
			for z in range(center.y - band, center.y + band + 1):
				var tile := grid.get(Vector2i(x, z)) as Tile
				if tile and not _active.has(tile) and tile.distance_squared(pos) <= tile.reach * tile.reach:
					_active[tile] = true
	for tile in _active:
		var distance := sqrt(tile.distance_squared(pos)) - tile.reach
		tile.wanted = distance <= 0.0 or (tile.wanted and distance <= HOLD)
		if tile.wanted and tile.count < tile.objects.size():
			tile.priority = distance
			tile.urgent = distance <= STEP - LEAD
			_load.append(tile)
		elif not tile.wanted:
			_drop.append(tile)
	# _active keeps insertion order. Finish evicting older cells before
	# a new camera jump can put more recent ones ahead of them.
	_drop.reverse()
	# Mount urgent geometry first. A close model supplies its own windows.
	_load.sort_custom(func(a: Tile, b: Tile) -> bool:
		if a.urgent != b.urgent:
			return b.urgent
		return a.windows if a.windows != b.windows else a.priority > b.priority)


func stream_at(world_position: Vector3, immediate := false) -> void:
	var pos := to_local(world_position)
	var jump := _eye.distance_squared_to(pos)
	if immediate or jump >= STEP * STEP:
		_refresh(pos)
	if _load.is_empty() and _drop.is_empty():
		return
	_process_queues(Time.get_ticks_usec() + FRAME_US, immediate)


func _process_queues(deadline: int, immediate := false) -> void:
	_load_until(deadline, immediate)
	# A continuous stream of prefetches must not starve eviction.
	var released := 0
	while not _drop.is_empty():
		var tile: Tile = _drop.back()
		while tile.count > 0:
			if not immediate and released >= MIN_RELEASE and Time.get_ticks_usec() >= deadline:
				return
			tile.count -= 1
			if is_instance_valid(tile.objects[tile.count]):
				_unmount(tile.objects[tile.count], tile.windows)
				released += 1
		_active.erase(tile)
		_drop.pop_back()


func _load_until(deadline: int, immediate: bool) -> void:
	while not _load.is_empty():
		var tile: Tile = _load.back()
		# Never postpone a cell if the next 16 m can expose its near band.
		var urgent := immediate or tile.urgent
		while tile.count < tile.objects.size():
			if is_instance_valid(tile.objects[tile.count]):
				_mount(tile.objects[tile.count], tile.windows)
			tile.count += 1
			if not urgent and Time.get_ticks_usec() >= deadline:
				return
		_load.pop_back()

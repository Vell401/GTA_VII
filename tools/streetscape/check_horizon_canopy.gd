extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const District := preload("res://scripts/game/session/district.gd")
const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const Horizon := preload("res://scripts/streetscape/trees/horizon_canopy.gd")

var templates := {}
var problems: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		problems.append(label)
		push_error(label)


func _row(kind: String, variant: int, point: Vector3, size: float, yaw: float) -> Dictionary:
	return {"kind": kind, "variant": variant, "position": point, "scale": size, "rotation": yaw}


func _width(points: PackedVector3Array, indices: PackedInt32Array, axis: Vector3, y: float) -> float:
	var left := INF
	var right := -INF
	for i in range(0, indices.size(), 3):
		for j in 3:
			var a := points[indices[i + j]]
			var b := points[indices[i + (j + 1) % 3]]
			if (a.y < y) == (b.y < y):
				continue
			var across := axis.dot(a.lerp(b, (y - a.y) / (b.y - a.y)))
			left = minf(left, across)
			right = maxf(right, across)
	return right - left


func _pine(key: String, arrays: Array, box: AABB) -> void:
	# Above the lowest whorl a smooth cone can only get narrower. Check
	# that projecting branches still interrupt the profile from all sides.
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var diameter := maxf(box.size.x, box.size.z)
	for direction in 6:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, PI * direction / 6.0)
		var previous := INF
		var extensions := 0
		for i in range(16, 39):
			var width := _width(points, indices, axis, box.end.y * i / 40.0)
			if width > previous + diameter * .03:
				extensions += 1
			previous = width
		_check(extensions >= 2, "%s branch profile at %d degrees" % [key, direction * 30])


func _shade(key: String, arrays: Array, box: AABB) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var low := Vector2.ZERO
	var high := Vector2.ZERO
	var brightest := 0.0
	for i in points.size():
		if paint[i].r >= paint[i].g:
			continue
		brightest = maxf(brightest, paint[i].g)
		if points[i].y < box.end.y * .55:
			low += Vector2(paint[i].g, 1)
		elif points[i].y > box.end.y * .77:
			high += Vector2(paint[i].g, 1)
	_check(brightest > .25 and brightest < .62, key + " muted olive highlights")
	_check(low.y > 0 and high.y > 0 and low.x / low.y < high.x / high.y, key + " shaded lower branches")


func _grove() -> void:
	var rows := []
	for x in 8:
		for z in 8:
			rows.append(_row("pine", 0, Vector3(x * 16, 0, z * 16), 1, 0))
	var tile := Node3D.new()
	var proxy := Horizon.add_to(tile, rows, templates)
	var arrays := proxy.mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tones := {}
	var stride := colors.size() / rows.size()
	for i in rows.size():
		tones[colors[i * stride]] = true
	_check(tones.size() >= 4, "Repeated pine template receives distinct grove shades")
	var material := proxy.mesh.surface_get_material(0) as ShaderMaterial
	var dapple := material.get_shader_parameter(&"dapple") as Texture2D
	_check(dapple and dapple.get_width() == 64 and dapple.get_height() == 64, "Compact dapple texture")
	tile.free()
	rows.reverse()
	tile = Node3D.new()
	var next := Horizon.add_to(tile, rows, templates)
	var repainted: PackedColorArray = next.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var stable := true
	for i in rows.size():
		var opposite := rows.size() - i - 1
		for v in stride:
			stable = stable and colors[i * stride + v] == repainted[opposite * stride + v]
	_check(stable, "Rebuilding in reverse order keeps every vertex pigment")
	_check(next.mesh.surface_get_material(0) == material, "All tiles share the same horizon shader and texture")
	tile.free()


func _variants() -> Array:
	var entries := []
	for species: String in Street.PLANTS:
		for variant in Street.PLANT_VARIANT_COUNT:
			var row := _row(species, variant, Vector3.ZERO, 1, 0)
			var tile := Node3D.new()
			Street.build_game(tile, [row], templates, true)
			var key := "%s_%d" % [species, variant]
			var proxy := Horizon.add_to(tile, [row], templates)
			if not Street.is_canopy(species):
				_check(proxy == null and tile.get_child_count() == 1, key + " should stay short range")
				tile.free()
				continue
			var near: Mesh = templates[key].mesh
			var source := near.get_aabb()
			var bounds := proxy.mesh.get_aabb()
			var arrays := proxy.mesh.surface_get_arrays(0)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var range_data: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var ratio := bounds.size / source.size
			var valid := true
			for i in range(0, indices.size(), 3):
				var a := points[indices[i]]
				var b := points[indices[i + 1]]
				var c := points[indices[i + 2]]
				valid = valid and (b - a).cross(c - a).length() > .00001
			_check(valid, key + " nondegenerate triangles")
			_check(proxy.mesh.get_surface_count() == 1 and indices.size() <= 180 and indices.size() >= 72,
					key + " one inexpensive surface")
			_check(absf(bounds.position.y) < .001 and ratio.y > .90 and ratio.y < 1.06, key + " height")
			_check(minf(ratio.x, ratio.z) > .61 and maxf(ratio.x, ratio.z) < 1.10, key + " breadth")
			_check(is_equal_approx(range_data[3], float(Street.GAME_PLANT_RANGES[species]) - 32.0),
					key + " staggered overlap")
			_check(proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and
					proxy.gi_mode == GeometryInstance3D.GI_MODE_DISABLED, key + " no shadow or GI draw")
			var unit_normals := true
			for normal in normals:
				unit_normals = unit_normals and absf(normal.length() - 1.0) < .0002
			_check(unit_normals, key + " unit normals")
			if species == "pine":
				_pine(key, arrays, bounds)
			if species in ["pine", "italian_cypress"]:
				_shade(key, arrays, bounds)
			tile.free()
			var origin := Vector3(-1784 + 19 * (entries.size() % 8), 3 + variant,
					-1232 + 26 * floori(entries.size() / 8.0))
			entries.append(_row(species, variant, origin, .72 + .05 * variant, .41 * entries.size()))
	return entries


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	var layer := Node3D.new()
	world.add_child(layer)
	var rows := _variants()
	_grove()
	rows.append(_row("tree", 0, Vector3(-1700, 31, -1150), 1.35, .72))
	var before := rows.duplicate(true)
	var tile := Node3D.new()
	Street.build_game(tile, rows, templates, true)
	var proxy := Horizon.add_to(tile, rows, templates, layer)
	layer.add_child(tile)
	_check(rows == before, "Renderer leaves authored placements untouched")
	var nearby := {}
	for row: Dictionary in rows:
		var key := "%s_%d" % [row.kind, row.variant]
		var instance := Transform3D(Basis(Vector3.UP, row.rotation).scaled(Vector3.ONE * row.scale), row.position)
		var bounds: AABB = instance * templates[key].mesh.get_aabb()
		if nearby.has(key):
			nearby[key] = nearby[key].merge(bounds)
		else:
			nearby[key] = bounds
	var roots := {}
	var groups := {}
	var arrays := proxy.mesh.surface_get_arrays(0)
	var pairs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bands: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	for i in pairs.size():
		roots[pairs[i]] = true
		groups[Vector3(bands[i * 4], bands[i * 4 + 1], bands[i * 4 + 2])] = true
	_check(roots.size() == rows.size() and groups.size() == nearby.size(), "Every root and near batch represented once")
	for row: Dictionary in rows:
		_check(roots.has(Vector2(row.position.x, row.position.z)), "Root matches world XZ")
	var first := proxy.visibility_range_begin
	var center := proxy.mesh.get_aabb().get_center()
	for key in nearby:
		var point: Vector3 = nearby[key].get_center()
		_check(groups.has(point), "Near bounds for " + key)
		var kind: String = key.rsplit("_", true, 1)[0]
		_check(first + center.distance_to(point) + 85 < float(Street.GAME_PLANT_RANGES[kind]) - 32,
				"No distance gap in " + key)
	_check(first > 0 and proxy.visibility_range_end == Horizon.RANGE, "Street visibility")
	camera.global_position = Vector3(362, 1400, 2250)
	await process_frame
	await process_frame
	_check(proxy.visibility_range_end == Horizon.PANORAMA, "Aerial visibility")
	var old: WeakRef = weakref(proxy)
	tile.free()
	_check(old.get_ref() == null, "Tile removal releases the far mesh")
	var replacement := Node3D.new()
	var next := Horizon.add_to(replacement, rows, templates, layer)
	layer.add_child(replacement)
	_check(next.visibility_range_end == Horizon.PANORAMA, "Replacement inherits active altitude")
	world.remove_child(layer)
	camera.global_position.y = 5
	world.add_child(layer)
	await process_frame
	_check(next.visibility_range_end == Horizon.RANGE, "Reattachment restores street range")
	world.free()
	_repaint()
	print("HORIZON_CANOPY_CHECK ", JSON.stringify({"checks": checks, "errors": problems}))
	quit(0 if problems.is_empty() else 1)


func _repaint() -> void:
	var doc := Document.new()
	var live := Document.Plantings.new()
	root.add_child(live)
	for i in Street.LARGE_PLAN:
		doc.layout.pieces.append({"id": "avenue_straight_32",
				"pose": Transform3D(Basis.IDENTITY, Vector3(800, 0, i * 32))})
	doc.layout.rebuild_ports()
	for x in [20, 214]:
		doc.plantings.append({"species": ["live_oak", "tall_palm"], "points": [[x, 20], [x, 56]],
				"radius": 1, "pattern": "row", "spacing": 9})
	live.refresh(doc)
	var first := live.get_node(^"Grove_0_0/HorizonCanopy")
	var other: WeakRef = weakref(live.get_node(^"Grove_1_0/HorizonCanopy"))
	_check(live.count == 10 and live.find_children("HorizonCanopy", "MeshInstance3D", true, false).size() == 2,
			"One far draw per tile, no extra plant records")
	_check(live.find_children("*", "CollisionShape3D", true, false).size() == 10, "One collision per trunk")
	_play_copy(doc, live)
	doc.plantings.pop_back()
	live.refresh(doc)
	_check(live.count == 5 and not other.get_ref() and first == live.get_node(^"Grove_0_0/HorizonCanopy"),
			"Erasure frees its tile and retains its unchanged neighbour")
	live.refresh(doc, true)
	_check(live.find_children("HorizonCanopy", "MeshInstance3D", true, false).is_empty(),
			"Export keeps the full-detail sources")
	live.free()


func _play_copy(doc: Document, live: Document.Plantings) -> void:
	var play := District.PlayPlan.new()
	play._content = Node3D.new()
	root.add_child(play._content)
	doc._planting_node = live
	play.preview = doc
	play.plantings = doc.plantings.duplicate(true)
	play._refresh_plantings()
	play.preview = null
	doc._planting_node = null
	var other := play._planting_node
	_check(other and other != live and other.count == live.count and other._tiles.size() == live._tiles.size(),
			"Play gets separate nodes with the same accepted strokes")
	_check(Horizon.watch(other) != Horizon.watch(live) and Horizon.watch(other).layer == other,
			"The two cameras retain independent ranges")
	for shape: CollisionShape3D in live.find_children("*", "CollisionShape3D", true, false):
		var twin := other.get_node_or_null(live.get_path_to(shape)) as CollisionShape3D
		_check(twin and twin != shape and twin.shape == shape.shape and twin.global_transform == shape.global_transform
				and twin.get_parent().has_meta(&"planting_trunks"), "Independent physics bodies with matching trunk poses")
	for near: MultiMeshInstance3D in live.find_children("*", "MultiMeshInstance3D", true, false):
		var twin := other.get_node_or_null(live.get_path_to(near)) as MultiMeshInstance3D
		_check(twin and twin.multimesh == near.multimesh, "Reuse transforms without replaying the brush")
	var crown := other.get_node(^"Grove_0_0/HorizonCanopy") as MeshInstance3D
	var editor := live.get_node(^"Grove_0_0/HorizonCanopy") as MeshInstance3D
	_check(crown.mesh == editor.mesh, "Independent visibility for shared canopy buffers")
	crown.visibility_range_end = Horizon.PANORAMA
	play._content.free()
	_check(is_instance_valid(editor) and editor.visibility_range_end == Horizon.RANGE,
			"Leaving play keeps the editor's range and trees")

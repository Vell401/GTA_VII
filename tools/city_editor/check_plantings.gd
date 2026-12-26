extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const Browser := preload("res://tools/asset_browser_catalog.gd")
const Plantings := preload("res://scripts/world/plantings.gd")
const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const Brush := preload("res://tools/city_editor/plantings_tool.gd")
const Placement := preload("res://tools/city_editor/placement.gd")
const Outline := preload("res://tools/city_editor/selection_overlay.gd")
const UI := preload("res://tools/city_editor/ui_style.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const STORE := "res://.godot/city-plantings/"
const TREES := {"sycamore": .55, "eucalyptus": .31, "italian_cypress": .16, "magnolia": .23}

var doc := Document.new()
var stage := Node3D.new()
var camera := Camera3D.new()
var ground := Document.Ground.new()
var outline: Outline
var placement: Placement
var brush: Brush
var checks := 0
var failed := 0
var output := ""
var status := ""


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)


func notice(value: String) -> void:
	status = value


func command(id: String) -> void:
	brush.set_active(id == "plantings")


func _run() -> void:
	output = STORE + RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute(output)
	root.add_child(stage)
	stage.add_child(camera)
	stage.add_child(ground)
	if "--capture" in OS.get_cmdline_user_args():
		await _capture()
	else:
		await _catalog()
		_validation()
		_samples()
		_obstacles()
		_obstacle_index()
		_large_neighbors()
		_reuse()
		_surface_reuse()
		_append_strokes()
		_append_validation()
		_streaming()
		_live()
		await _files()
		await _editor()
		doc.bind_stage(null)
	stage.free()
	print("CITY_PLANTINGS_CHECK checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)


func _catalog() -> void:
	var cards := {}
	for item in Browser.collect():
		if item.group == Browser.Group.PLANTS: cards[item.id] = item
	var row := []
	var hand_placed := Node3D.new()
	stage.add_child(hand_placed)
	_expect(Street.CITY_TREES == TREES.keys() and Street.PLANT_VARIANT_COUNT == 4, "Four new trees with four variants")
	for id: String in TREES:
		_expect(doc.catalog.entry(id).get("group") == "vegetation" and Street.is_canopy(id)
				and Street.GAME_PLANT_RANGES.has(id), "%s is available in the city" % id)
		var model := doc.catalog.instantiate_object(id, true)
		_expect(model != null and model.has_node("EditorPick") and model.has_node("Trunk/Shape"),
				"%s has a pickable crown and a physical trunk" % id)
		var x := 20 * row.size()
		if model:
			model.position.x = x
			hand_placed.add_child(model)
		row.append({"species": [id], "points": [[x, 25]], "radius": 1, "spacing": 10, "variation": 0})
		for variant in 4:
			var key := "%s/%d" % [id, variant]
			var card: Dictionary = cards.get(key, {})
			_expect(card.get("source") == "res://scripts/streetscape/trees/%s.gd" % id, "%s catalogue entry" % key)
			if not card.is_empty():
				var preview := Node3D.new()
				card.assemble.call(preview)
				var batch := preview.get_child(0) as MultiMeshInstance3D
				_expect(batch and batch.multimesh.mesh.get_surface_count() >= 2 and batch.multimesh.mesh.get_aabb().size.y > 3,
						"%s actually assembles in the 3D catalogue" % key)
				preview.free()
	_expect(doc.bind_stage(stage) == OK and doc.replace_layer("plantings", row) and doc._planting_node.count == 4,
			"All four trees assemble with the brush")
	await physics_frame
	await physics_frame
	var space := stage.get_world_3d().direct_space_state
	for i in TREES.size():
		var id: String = TREES.keys()[i]
		var radius: float = TREES[id]
		for z in [0, 25]:
			var a := Vector3(20 * i, 1.4, z - 1)
			var b := a + Vector3.BACK * 2
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
			_expect(not hit.is_empty() and absf(hit.position.z - (z - radius)) < .025, "%s trunk radius at z=%d" % [id, z])
			var side := Vector3.RIGHT * (radius + .12)
			_expect(space.intersect_ray(PhysicsRayQueryParameters3D.create(a + side, b + side, 1)).is_empty(),
					"%s crown leaves room beside the trunk at z=%d" % [id, z])
	hand_placed.free()
	doc.bind_stage(null)
	doc.new_empty()


func _row() -> Dictionary:
	return {"species": ["live_oak", "jacaranda", "shore_pine"], "points": [[5, 5], [35, 5]],
			"radius": 4, "spacing": 5, "pattern": "row", "seed": 37}


func _validation() -> void:
	doc.new_empty()
	_expect(Plantings.validate(_row()), "Valid mixed row")
	for field: Array in [["points", []], ["points", [[0, INF]]], ["points", [1]], ["points", [[1, 15000]]],
			["pattern", "bad"], ["seed", .5], ["erase", 1], ["species", []], ["species", [null]],
			["species", ["unknown"]], ["radius", 0], ["scale", NAN], ["spacing", 0], ["variation", 1]]:
		var bad := _row()
		bad[field[0]] = field[1]
		_expect(not doc.replace_layer("plantings", [bad]), "Reject malformed %s" % field[0])
	_expect(not doc.dirty and not doc.can_undo(), "Validation leaves the plan untouched")
	_expect(not Plantings.validate({"species": ["palm"], "points": [[0, 0], [4000, 3000]],
			"radius": 64, "spacing": .5}), "Refuse a runaway stroke before sampling")


func _samples() -> void:
	var site := Plantings.Site.new(doc)
	var row := _row()
	var line := site.paint(row, false)
	_expect(line.size() == 7 and line.back().position.x == 35 and site.tiles().is_empty(),
			"Row follows metres, preview leaves no instances")
	row.points = [[5, 5], [8, 5], [8, 17]]
	var bent := site.paint(row, false)
	_expect(bent.size() == 4 and bent[1].position.z == 7, "Spacing continues through a bend")
	row.points = [[5, 5], [35, 50]]
	row.pattern = "scatter"
	row.radius = 11
	var first := site.paint(row, false)
	_expect(first.size() > 35 and first == site.paint(row, false), "Deterministic scatter along a diagonal")
	row.seed += 1
	_expect(first != site.paint(row, false), "Changing the seed changes the planting")
	row.species = ["jacaranda"]
	row.variation = 0
	row.scale = .8
	var single := site.paint(row)
	_expect(single.all(func(p: Dictionary) -> bool:
		return p.kind == "tree" and p.variant in [1, 3] and is_equal_approx(p.scale, .8)
	), "A single species retains only its own variants")
	_expect(site.paint(row, false).is_empty(), "Repeated stroke does not stack duplicate trunks")
	_expect(site.paint({"erase": true, "points": [], "radius": 4.0}, false).is_empty(),
			"An empty eraser preview selects nothing")
	var erase := {"erase": true, "points": [[5, 5], [35, 50]], "radius": 11.1}
	_expect(site.paint(erase).size() == single.size() and site.tiles().is_empty() and site.paint(row) == single,
			"Erase only previous rows and permit replanting")


func _obstacles() -> void:
	doc.add_road("street_straight_32", Vector3.ZERO)
	doc.add_road("canal_32", Vector3(0, 0, 32))
	doc.add_road("quay_32", Vector3(0, 0, 60))
	doc.add_road("park_straight_24", Vector3(0, 0, 105))
	doc.add_object("redwood_corner", Vector3(-30, 0, 0), 35)
	doc.add_object(Document.Catalog.WATER_ID, Vector3(2000, -1.05, 0), 45)
	doc.add_object(Document.Catalog.LAWN_ID, Vector3(95, 1, 0), 25)
	doc.add_surface({"style": "brick", "rect": [50, 0, 60, 10]})
	doc.add_surface({"style": "clover", "points": [[40, 1, 20], [60, 3, 20], [60, 3, 40], [40, 1, 40]]})
	doc.add_surface({"style": "worn_path", "strip": [[40, 1, 30], [60, 3, 30]], "width": 1.5})
	doc.presentation.walkers = [{"points": [[-5, 0, 32], [-40, 0, 32]], "count": 1}]
	var site := Plantings.Site.new(doc)
	for p: Vector2 in [Vector2(12, 0), Vector2(12, 6), Vector2(12, 32), Vector2(12, 80),
			Vector2(12, 105), Vector2(-30, 0), Vector2(2000, 0), Vector2(55, 5), Vector2(50, 30), Vector2(-20, 32)]:
		_expect(not is_finite(site.height(p)), "Protected footprint at %s" % p)
	_expect(is_finite(site.height(Vector2(15, 11))), "Plantable verge beyond the sidewalk")
	_expect(is_equal_approx(site.height(Vector2(95, 0)), 1.0) and is_equal_approx(site.height(Vector2(50, 25)), 2.0),
			"Rotated lot and tilted lawn use their visible tops")
	doc.new_empty()


func _obstacle_index() -> void:
	var site := Plantings.Site.new(Document.new())
	# Footprints on either side of the origin, exactly touching an edge
	# and reaching across it only by the allowed 1.5 m clearance.
	for x in [-96.0, -48.0, 0.0, 48.0, 96.0]:
		site._area(PackedVector2Array([Vector2(x - 1.5, -12)]), 0.0, false)
		site._area(PackedVector2Array([Vector2(x + .25, 12)]), .2, false)
	var before := site._regions.size()
	site._area(PackedVector2Array([Vector2(-12999, -12999), Vector2(12999, 12999)]), .8, false)
	_expect(site._regions.size() == before and site._wide.size() == 1, "Bound storage for long diagonal paths")
	site._area(PackedVector2Array([Vector2(-72, -24), Vector2(72, -24)]), 2.0, false)
	for x in range(-6, 6):
		for z in range(-3, 3):
			var key := Vector2i(x, z)
			var side := Plantings.Terrain.TILE
			var tile := Rect2(Vector2(key) * side, Vector2.ONE * side)
			var expected := site._areas.filter(func(a: Dictionary) -> bool: return tile.intersects(a.box))
			_expect(site._tile_areas(key) == expected, "Match ordered obstacle scan for tile %s" % key)
	_expect(not is_finite(site.height(Vector2(-48.25, 12), .31))
			and is_finite(site.height(Vector2(-48.25, 12), .29)), "Clearance through a negative region boundary")
	_expect(not is_finite(site.height(Vector2(1024, 1024))), "A distant part of a long path still blocks planting")


func _matches_replay(plan: Document) -> bool:
	var fresh := Plantings.Site.new(plan).tiles()
	var existing := plan._planting_node._tiles
	if fresh.size() != existing.size():
		return false
	for key in fresh:
		if not existing.has(key) or existing[key].rows != fresh[key]:
			return false
	return true


func _reuse() -> void:
	var plan := Document.new()
	var parent := Node3D.new()
	stage.add_child(parent)
	plan.bind_stage(parent, ground)
	var row := _row()
	row.points = [[0, 5], [30, 5]]
	row.spacing = 1.65
	row.variation = 0.0
	plan.replace_layer("plantings", [row])
	var layer := plan._planting_node
	var probes := layer._probes
	var original := Plantings.Site.new(plan).tiles()
	var post := plan.add_object("harbor_removable_bollard", Vector3(-2, 0, 5))
	_expect(post >= 0 and probes and layer._probes == probes and _matches_replay(plan),
			"An obstacle in the same tile but outside all clearances keeps the probes")
	_expect(plan.set_transform("object", post, Vector3.ZERO, 37) and plan.undo() and plan.redo()
			and layer._probes == probes and _matches_replay(plan), "Remote move, undo and redo reuse the planting")
	var brush_site := layer.preview_site(plan)
	_expect(not layer._neighbors.is_empty() and not is_finite(brush_site.height(Vector2.ZERO))
			and is_finite(brush_site.height(Vector2(-2, 5))), "The brush uses the current obstacle after a remote edit")
	var eraser := {"erase": true, "points": [[0, 5], [30, 5]], "radius": 2}
	var fresh := Plantings.Site.new(plan)
	var preview := brush_site.paint(eraser, false)
	_expect(not preview.is_empty() and preview == fresh.paint(eraser, false)
			and brush_site.paint(row, false) == fresh.paint(row, false), "Brush and eraser preview match a full replay")
	if not preview.is_empty():
		preview[0].position = Vector3.ZERO
	_expect(brush_site.tiles() == original, "Editing a preview result leaves the cached plants intact")
	brush_site.paint(eraser)
	_expect(brush_site.tiles().is_empty() and layer.preview_site(plan).tiles() == original,
			"Changing a temporary site leaves the live planting untouched")
	_expect(plan.set_transform("object", post, Vector3(0, 0, 5), 0)
			and layer._probes != probes and _matches_replay(plan), "Entering a row reruns neighbour checks")
	var displaced := Plantings.Site.new(plan).tiles()
	_expect(original[Vector2i.ZERO][-1].position != displaced[Vector2i.ZERO][-1].position,
			"A blocked first seed shifts the far end of the crowded row")
	probes = layer._probes
	_expect(plan.set_transform("object", post, Vector3(0, 1, 5), 0) and layer._probes == probes
			and _matches_replay(plan), "Equivalent footprint preserves the current result")
	_expect(plan.remove("object", post) and layer._probes != probes and _matches_replay(plan)
			and original == Plantings.Site.new(plan).tiles(), "Removal restores a rejected seed")
	_expect(plan.undo() and _matches_replay(plan) and plan.redo() and _matches_replay(plan),
			"Removal history restores all of the affected trees")
	probes = layer._probes
	var pad := {"op": "flatten", "center": [15, 5], "size": [32, 16], "height": 2.25}
	_expect(plan.replace_layer("terrain", [pad]) and layer._probes != probes and _matches_replay(plan),
			"Grading invalidates the sampled slopes")
	probes = layer._probes
	_expect(plan.add_object(Document.Catalog.LAWN_ID, Vector3(12, 3, 5)) >= 0
			and layer._probes != probes and _matches_replay(plan), "A raised lawn changes planting heights")
	probes = layer._probes
	probes._count = Plantings.PlacementProbes.LIMIT
	probes.record(Vector2i.ZERO, Vector2.ZERO, 0.0)
	_expect(probes._cells.is_empty() and plan.add_object("palisade_bench", Vector3(75, 0, 5)) >= 0
			and layer._probes != probes and _matches_replay(plan), "An oversized brush falls back to replay")
	plan.bind_stage(null)
	parent.free()


func _large_neighbors() -> void:
	var plan := Document.new()
	# Across zero, the largest existing trunk can still block a candidate
	# more than six metres away. Tangency itself remains legal.
	var trunk := {"position": Vector3(-.25, 0, -.25), "space": 3.75}
	var previous := {Vector2i(-1, -1): [trunk]}
	var site := Plantings.Site.new(plan, null, previous)
	var row := {"species": ["live_oak"], "points": [[5.99, -.25]], "pattern": "row",
			"radius": 1, "spacing": 2.5, "scale": 2.0, "variation": 0.0}
	_expect(site.paint(row, false).is_empty(), "Keep the maximum exclusion across the cell edge")
	row.points = [[6, -.25], [11, -.25]]
	var preview := site.paint(row, false)
	_expect(preview.size() == 2 and preview[0].position.x == 6 and preview[1].position.x == 11
			and site.paint(row) == preview and previous.size() == 1, "Match preview and commit at exact trunk spacing")
	# Separated lattice vertices can occupy the same cache slot.
	plan.replace_layer("terrain", [{"op": "raise", "points": [[.5, .5]], "radius": 4, "strength": 2}])
	site = Plantings.Site.new(plan)
	var original := Plantings.Terrain.new(plan.layout, plan.terrain)
	for x: float in [.5, 16.5, -.5, -16.5, .5]:
		_expect(site.height(Vector2(x, .5)) == original.height_at(x, .5) + Document.Ground.LEVEL,
				"Recheck the lattice position before reusing its exact height")


func _append_validation() -> void:
	var plan := Document.new()
	var parent := Node3D.new()
	stage.add_child(parent)
	plan.bind_stage(parent, ground)
	var first := _row()
	var cut := {"erase": true, "points": [[5, 5]], "radius": 1.0}
	_expect(plan.append_planting(first), "A brush can start an empty layer")
	var layer := plan._planting_node
	var probes := layer._probes
	_expect(not plan.append_planting({"erase": true, "points": [], "radius": 1.}), "Validate every new stroke")
	var rows := plan.plantings
	var species: Array = rows[0].species
	species[0] = &"live_oak"
	_expect(not plan.append_planting(cut) and is_same(plan.plantings, rows), "Validate type changes through a nested alias")
	species[0] = "live_oak"
	_expect(plan.append_planting(cut) and layer._probes == probes, "Append to a verified prefix")
	cut.points[0][0] = -12
	_expect(plan.plantings[-1].points[0][0] == 5 and _matches_replay(plan), "Detach the input stroke")
	var last := plan.plantings[-1]
	rows[0].radius = 0
	_expect(not plan.undo() and plan.plantings.size() == 2, "Reject damaged history without moving the cursor")
	rows[0].radius = 4
	_expect(plan.undo(), "Undo the verified append")
	last.points[0][0] = false
	_expect(not plan.redo() and plan.plantings.size() == 1, "Reject a mutation through the old erase row")
	last.points[0][0] = 5
	_expect(plan.redo() and _matches_replay(plan), "Redo after the row is fixed")
	probes = layer._probes
	rows[0].points[0][0] = 4
	_expect(plan.append_planting(cut) and layer._probes != probes and _matches_replay(plan),
			"Replay a valid change through a retained reference")
	rows[0].radius = .25
	_expect(plan.bind_stage(parent, ground) == OK and not plan.append_planting(cut),
			"Binding a raw layer does not certify malformed strokes")
	plan.bind_stage(null)
	parent.free()


func _append_strokes() -> void:
	var plan := Document.new()
	var parent := Node3D.new()
	stage.add_child(parent)
	plan.bind_stage(parent, ground)
	var first := _row()
	plan.replace_layer("plantings", [first])
	var layer := plan._planting_node
	var probes := layer._probes
	var saved := layer.preview_site(plan)
	var original := saved.tiles()
	var copy := layer.play_copy() as Plantings
	var brush := layer.preview_site(plan, true)
	var erase := {"erase": true, "points": [[5, 5], [12, 5]], "radius": 1.0}
	_expect(plan.replace_layer("plantings", [first, erase]) and layer._probes == probes and layer.owns_brush(brush)
			and brush.tiles() == Plantings.Site.new(plan).tiles() and _matches_replay(plan), "Extend the live eraser")
	_expect(saved.tiles() == original and copy._tiles[Vector2i.ZERO].rows == original[Vector2i.ZERO]
			and not copy._probes, "Older previews and the playable copy keep their original plants")
	copy.free()
	var slab := plan.add_surface({"style": "concrete", "rect": [4, 17, 6, 19]})
	brush = layer.preview_site(plan, true)
	var next := _row()
	next.points = [[5, 18], [35, 18]]
	var old := brush.paint(next, false)
	_expect(plan.set_transform("surface", slab, Vector3(25, .15, 18), 0)
			and layer._probes == probes and not layer.owns_brush(brush), "Discard obsolete obstacles even when the previous grove stays")
	brush = layer.preview_site(plan, true)
	var expected := brush.paint(next, false)
	var samples := probes._count
	_expect(old != expected and plan.replace_layer("plantings", [first, erase, next]) and layer._probes == probes
			and probes._count > samples and layer.owns_brush(brush) and _matches_replay(plan),
			"The next stroke uses the moved pavement and adds its rejected samples")
	_expect(plan.remove("surface", slab) and layer._probes != probes and _matches_replay(plan),
			"Removing the obstacle restores rejected samples from the new stroke")
	probes = layer._probes
	_expect(plan.undo() and plan.undo() and layer._probes != probes and _matches_replay(plan)
			and plan.redo() and _matches_replay(plan), "Undo and redo match a full replay")
	probes = layer._probes
	plan.plantings[0].points[0][0] = 4
	_expect(plan.replace_layer("plantings", plan.plantings + [erase]) and layer._probes != probes
			and _matches_replay(plan), "A direct change to a previous stroke requires a full replay")
	plan.bind_stage(null)
	parent.free()


func _surface_reuse() -> void:
	var plan := Document.new()
	var parent := Node3D.new()
	stage.add_child(parent)
	plan.bind_stage(parent, ground)
	plan.replace_layer("plantings", [_row()])
	var layer := plan._planting_node
	var probes := layer._probes
	var slab := plan.add_surface({"style": "concrete", "rect": [4, 17, 6, 19]})
	_expect(slab == 0 and layer._probes == probes and _matches_replay(plan),
			"Keep trees on a paving edit away from every tested point")
	_expect(plan.set_transform("surface", slab, Vector3(5, .15, 5), 0) and layer.count == 6
			and layer._probes != probes and _matches_replay(plan), "Moving a slab onto a tree blocks its planting")
	probes = layer._probes
	_expect(plan.set_surface_style(slab, "brick") and plan.undo() and plan.redo()
			and layer._probes == probes and _matches_replay(plan), "Changing a hard finish keeps the exclusion")
	_expect(plan.set_surface_style(slab, "lawn") and layer.count == 7 and layer._probes != probes
			and _matches_replay(plan), "A lawn can restore a tree in the same footprint")
	probes = layer._probes
	_expect(plan.set_surface_style(slab, "clover") and layer._probes == probes and _matches_replay(plan),
			"Keep roots on a change between level lawns")
	_expect(plan.set_transform("surface", slab, Vector3(5, 1.15, 5), 0) and layer._probes != probes
			and _matches_replay(plan) and plan.undo() and _matches_replay(plan), "Lifting the same lawn changes root heights")
	plan.remove("surface", slab)
	probes = layer._probes
	# The closing edge would hit the first trees if the open trail were treated as a polygon.
	var trail := plan.add_surface({"style": "worn_path", "strip": [[0, 5], [0, 15], [38, 15], [38, 5]], "width": 1.0})
	_expect(trail == 0 and layer._probes == probes and _matches_replay(plan), "Do not close a trail over the trees")
	_expect(plan.put_surface(Document.Paving.decode({"style": "worn_path",
			"strip": [[3, 5], [15, 5]], "width": 1.0}), trail) and layer._probes != probes
			and _matches_replay(plan) and plan.undo() and _matches_replay(plan), "Open trail and undo update the grove")
	plan.bind_stage(null)
	parent.free()


func _streaming() -> void:
	var plan := Document.new()
	for x in [20., 980., 4510.]:
		plan.plantings.append({"species": ["live_oak"], "points": [[x, 20], [x, 56]],
				"radius": 1, "pattern": "row", "spacing": 9})
		plan.plantings.append({"species": ["shrub"], "points": [[x, 72]],
				"radius": 1, "pattern": "row", "spacing": 3})
	var expected := Plantings.Site.new(plan).tiles()
	var layer := Plantings.new()
	stage.add_child(layer)
	layer.prepare_stream(plan)
	_expect(layer.count == 18 and layer._groves.size() == 3 and not layer._probes,
			"Prepare the game without an editor brush")
	var near := layer._groves[0]
	var edge := layer._groves[-1]
	for grove in layer._groves:
		var body := grove.tile as StaticBody3D
		var ids := body.get_shape_owners()
		_expect(ids.size() == 5 and not body.get_child_count() and body.has_meta(&"planting_trunks"),
				"One compact body with no visual nodes before the camera arrives")
		var trees := grove.data.trees.rows()
		for i in ids.size():
			var tree: Dictionary = expected[grove.key][i]
			var shape := body.shape_owner_get_shape(ids[i], 0) as CylinderShape3D
			var pose := body.shape_owner_get_transform(ids[i])
			_expect(tree.position == trees[i].position and tree.rotation == trees[i].rotation
					and tree.scale == trees[i].scale and tree.variant == trees[i].variant
					and pose.origin.is_equal_approx(tree.position + Vector3.UP * shape.height * tree.scale * .5)
					and pose.basis.get_scale().is_equal_approx(Vector3.ONE * tree.scale),
					"Keep exact row order, rotation, root and collider size")
	layer.stream_at(Vector3.ZERO, Vector3.ZERO, true)
	var original: WeakRef = weakref(near.detail)
	_expect(near.detail and near.low and near.horizon and not edge.horizon and not edge.detail and not edge.low,
			"A distant stand keeps only its physical trunks")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(4507, 1, 20), Vector3(4513, 1, 20), 1)
	var hit := layer.get_world_3d().direct_space_state.intersect_ray(ray)
	_expect(hit.get("collider") == edge.tile, "Remote spawn checks still see distant trunks")
	# Suspend the district with a queued peripheral tile, as on a trip to a port.
	layer.stream_at(Vector3(768, 0, 0), Vector3.ZERO)
	_expect(not layer._prefetch.is_empty() and not edge.horizon, "Only spare coverage waits in the queue")
	stage.remove_child(layer)
	stage.add_child(layer)
	layer.stream_at(Vector3.ZERO, Vector3.ZERO, true)
	layer.stream_at(Vector3.ZERO, Vector3.ZERO)
	_expect(not edge.horizon and layer._prefetch.is_empty(), "A different view cancels old prefetch requests")
	var prior := camera.global_position
	var altitude := Plantings.HorizonCanopy.watch(layer)
	camera.global_position = Vector3(0, 1200, 0)
	altitude._check()
	layer.stream_at(camera.global_position, Vector3.ZERO)
	_expect(edge.horizon and edge.horizon.visibility_range_end == Plantings.HorizonCanopy.PANORAMA,
			"Extend skyline coverage in flight without a horizontal move")
	layer.stream_at(camera.global_position, camera.global_position)
	_expect(not near.detail and not near.low and edge.horizon,
			"Flying high above the same grove drops ground-level batches")
	camera.global_position = Vector3.ZERO
	altitude._check()
	layer.stream_at(camera.global_position, Vector3.ZERO)
	_expect(not edge.horizon, "Release the extra horizon after landing")
	original = weakref(near.detail)
	camera.global_position = prior
	var cut := Vector3(4510, 0, 20)
	layer.stream_at(cut, Vector3.ZERO)
	_expect(near.detail == original.get_ref() and not near.horizon and edge.detail and edge.low and edge.horizon,
			"The camera can leave the player behind")
	layer.stream_at(cut, cut)
	_expect(not original.get_ref() and not near.low, "Retire distant meshes when both observers have left")
	layer.stream_at(Vector3.ZERO, Vector3.ZERO)
	_expect(near.detail and near.low and not edge.horizon, "A teleport restores all visible levels immediately")
	_replay_cache(plan, expected)
	var editor := Plantings.new()
	var copy := Plantings.new()
	stage.add_child(editor)
	stage.add_child(copy)
	editor._refresh_tiles(expected, true)
	copy.prepare_stream(plan, editor)
	copy.stream_at(Vector3.ZERO, Vector3.ZERO, true)
	var sky := editor.get_node(^"Grove_0_0/HorizonCanopy") as MeshInstance3D
	_expect(copy._groves[0].horizon.mesh == sky.mesh and copy._groves[0].horizon != sky
			and copy.count == editor.count and not copy._groves[-1].detail,
			"A suspended editor shares only immutable buffers with active tiles")
	copy.free()
	editor.free()
	plan.plantings[0].points[0][0] += 1
	plan.add_object("palisade_bench", Vector3(21, 0, 20))
	var changed := layer._placements(plan, null)
	_expect(changed.tiles[near.key].trees.points.size() < 5, "A moved obstacle invalidates the accepted trees")
	layer.free()


func _replay_cache(plan: Document, expected: Dictionary) -> void:
	var direct := Plantings.Replay.location(["--devtool-play-island", "--trace"])
	_expect(direct == Plantings.Replay.CACHE and Plantings.Replay.location([]) != direct
			and Plantings.Replay.location(["--devtool-island"]) != direct,
			"Partial plans and editor visits preserve the direct island snapshot")
	if not Plantings.Replay.available():
		return
	var path := output.path_join("replay-%d-%d.bin" % [OS.get_process_id(), Time.get_ticks_usec()])
	var file := FileAccess.open(path, FileAccess.WRITE_READ)
	_expect(file != null, "Open an isolated binary cache")
	if not file:
		return
	var replay := Plantings.Replay.new()
	replay.capture(expected)
	var site := Plantings.Site.new(plan, null, {}, false)
	var inputs := Plantings.Replay.signature(plan, site, Plantings)
	_expect(not inputs.is_empty() and replay.write(file, inputs), "Save only packed numeric arrays")
	file.seek(0)
	var restored := Plantings.Replay.new()
	_expect(restored.restore(file, inputs) and restored.encode() == replay.encode(),
			"Every position, turn, scale, variant and tile survives loading")
	file.seek(0)
	_expect(not Plantings.Replay.new().restore(file, Plantings.Replay.signature(plan, site, Document)),
			"Invalidate an older implementation")
	plan.plantings[0].points[0][0] += 1
	file.seek(0)
	_expect(not Plantings.Replay.new().restore(file, Plantings.Replay.signature(plan, site, Plantings)),
			"Notice an edit through a retained reference")
	plan.plantings[0].points[0][0] -= 1
	plan.presentation.walkers = [{"points": [[0, 0, 3], [9, 0, 3]], "count": 1}]
	var other := Plantings.Site.new(plan, null, {}, false)
	file.seek(0)
	_expect(not Plantings.Replay.new().restore(file, Plantings.Replay.signature(plan, other, Plantings)),
			"Recheck derived obstacle geometry")
	plan.presentation.erase("walkers")
	var raw := replay.encode()
	file.seek(Plantings.Replay.HEADER + 5)
	file.store_8(raw[5] ^ 1)
	file.seek(0)
	_expect(not Plantings.Replay.new().restore(file, inputs), "Reject a changed byte before decoding arrays")
	for offset in [8, 16, raw.size() - 1]:
		var broken := raw.duplicate()
		if offset == 8: broken.encode_u32(offset, 4294967295)
		elif offset == 16: broken.encode_float(offset, NAN)
		else: broken[offset] = 255
		file.seek(0)
		file.store_buffer(Plantings.Replay.checksum(inputs, broken))
		file.store_buffer(broken)
		file.seek(0)
		_expect(not Plantings.Replay.new().restore(file, inputs), "Reject bad counts, non-finite roots and invalid kinds")
	file.resize(Plantings.Replay.HEADER + 1)
	file.seek(0)
	_expect(not Plantings.Replay.new().restore(file, inputs), "Reject incomplete writes")
	file.close()
	DirAccess.remove_absolute(path)


func _live() -> void:
	_expect(doc.bind_stage(stage) == OK and doc.replace_layer("plantings", [_row()]), "Commit a complete stroke")
	var layer := doc._planting_node as Plantings
	_expect(layer.count == 7 and layer.find_children("*", "MultiMeshInstance3D", true, false).size() <= 7
			and layer.find_children("*", "CollisionShape3D", true, false).size() == 7, "Batches and physical trunks")
	var before := layer.get_child(0)
	doc.add_road("street_straight_32", Vector3(0, 0, -40))
	_expect(is_instance_valid(before) and layer.get_child(0) == before, "A distant change reuses the multimeshes")
	doc.set_transform("road", 0, Vector3.ZERO, 0)
	_expect(layer.count == 0 and doc.undo() and layer.count == 7, "Road edit and undo re-evaluate clearance")
	doc.add_surface({"style": "concrete", "rect": [4, 4, 6, 6]})
	_expect(layer.count == 6 and doc.undo() and layer.count == 7, "Paving edit and undo")
	doc.add_object("palisade_bench", Vector3(10, 0, 5))
	_expect(layer.count == 6 and doc.undo() and layer.count == 7, "Object edit and undo")
	var erase := {"erase": true, "points": [[4, 5], [16, 5]], "radius": 2}
	_expect(doc.replace_layer("plantings", [_row(), erase]) and layer.count == 4
			and doc.undo() and layer.count == 7 and doc.redo() and layer.count == 4, "Eraser is one history entry")
	var pad := {"op": "flatten", "center": [27, 5], "size": [32, 16], "height": 2.25}
	doc.replace_layer("terrain", [pad])
	var batch := layer.find_children("*", "MultiMeshInstance3D", true, false)[0] as MultiMeshInstance3D
	_expect(batch.multimesh.buffer.size() >= 12 and is_equal_approx(batch.multimesh.buffer[7], 2.25 + Document.Ground.LEVEL),
			"Plant roots follow the changed terrain")


func _files() -> void:
	var plan := output + "/plantings.json"
	var scene := output + "/plantings.tscn"
	var snapshot := Plantings.Site.new(doc).tiles()
	_expect(doc.save_json(plan) == OK and doc.load_json(plan) == OK and Plantings.Site.new(doc).tiles() == snapshot,
			"Seeded arrangement and eraser survive JSON")
	_expect(doc.export_scene(scene) == OK, "Export baked planting")
	var packed := ResourceLoader.load(scene, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	_expect(packed != null, "Reopen exported scene")
	doc.new_empty()
	if not packed: return
	var instance := packed.instantiate() as Node3D
	stage.add_child(instance)
	await physics_frame
	await physics_frame
	var trees := instance.get_node("Plantings")
	var positions := PackedFloat32Array()
	for batch: MultiMeshInstance3D in trees.find_children("*", "MultiMeshInstance3D", true, false):
		var buffer := batch.multimesh.buffer
		for i in range(3, buffer.size(), 12): positions.append(buffer[i])
	positions.sort()
	_expect(positions == PackedFloat32Array([20, 25, 30, 35]), "Export retains every rendered transform, including headless")
	_expect(trees.get_script() == null and trees.find_children("*", "MultiMeshInstance3D", true, false).size() > 0
			and trees.find_children("*", "CollisionShape3D", true, false).size() == 4,
			"Export carries multimeshes and trunk shapes without editor logic")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(20, 3.25, 4), Vector3(20, 3.25, 6), 1)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(ray)
	_expect(not hit.is_empty() and trees.is_ancestor_of(hit.collider), "Trunk blocks a player-height ray")
	instance.free()


func _editor() -> void:
	_expect(doc.bind_stage(stage, ground) == OK, "Bind editor ground for live brush previews")
	outline = Outline.new()
	placement = Placement.new()
	brush = Brush.new()
	root.size = Vector2i(1280, 800)
	camera.look_at_from_position(Vector3(12, 58, 18), Vector3(12, 0, 0))
	camera.make_current()
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.theme = UI.editor_theme()
	canvas.add_child(outline)
	outline.setup(camera)
	placement.overlay = outline
	placement.camera = camera
	placement.stage = stage
	var panel := VBoxContainer.new()
	panel.size = Vector2(234, 540)
	canvas.add_child(panel)
	canvas.add_child(brush)
	brush.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brush.setup(self, panel)
	brush.set_active(true)
	await physics_frame
	await physics_frame
	_expect(panel.get_combined_minimum_size().x <= 234, "Brush fits the narrow dock")
	brush._preset.item_selected.emit(1)
	brush._mix.button_pressed = false
	brush._species.live_oak.pressed.emit()
	var a := outline.screen(Vector3(0, Document.Ground.LEVEL, 0))
	var b := outline.screen(Vector3(25, Document.Ground.LEVEL, 0))
	brush.click(a, true)
	brush.hover(b)
	_expect(brush.dragging() and doc.plantings.is_empty() and brush.cancel() and not brush.dragging(),
			"Cancel a live stroke without touching the plan")
	brush.click(a, true)
	brush.hover(b)
	brush.click(b, false)
	_expect(doc.plantings.size() == 1 and doc.plantings[0].species == ["live_oak"] and doc._planting_node.count == 4,
			"Release commits the sampled row")
	_expect(doc.undo() and not doc.can_undo() and doc.plantings.is_empty() and doc.redo(), "One stroke, one undo")
	brush._buttons.erase.pressed.emit()
	brush.click(a, true)
	var site := brush._site
	brush.finish()
	_expect(site and site == brush._site and site._shared and site._probes == null, "Keep the open brush on the updated planting")
	_expect(doc.plantings.size() == 2 and doc._planting_node.count == 3, "Enter commits an eraser dab")
	brush._history.select(1)
	brush.click(b, true)
	_expect(brush._site and brush.dragging() and brush._history.get_selected_id() == 0,
			"Begin erasing with an older stroke selected")
	_expect(doc.add_object("palisade_bench", Vector3(70, 0, 20)) >= 0
			and not brush._site and not brush.dragging() and brush._preview.is_empty()
			and doc.undo() and doc.redo() and brush._history.get_selected_id() == 0,
			"Unrelated edits reset the preview but keep the selected stroke")
	brush._history.select(0)
	brush._remove.pressed.emit()
	_expect(doc.plantings.size() == 1 and doc._planting_node.count == 4, "Remove the selected eraser")
	_expect(brush._history.item_count == 1 and doc.undo() and brush._history.item_count == 2
			and brush._history.get_selected_id() == 1 and doc.redo() and brush._history.item_count == 1,
			"Removing a stroke, undo and redo update the list of strokes")
	brush.set_active(false)
	_expect(not brush.visible and not brush.dragging(), "Close brush mode")
	canvas.free()


func _capture() -> void:
	var light := Lighting.new()
	stage.add_child(light)
	ground.material.set_shader_parameter("show_grid", false)
	ground.material.set_shader_parameter("coastal_ground", true)
	var width := 0.0
	var height := 0.0
	var depth := 0.0
	var entries := []
	var templates := {}
	for id: String in TREES:
		var model := Street.new()._model(id, 0)
		templates[id + "_0"] = model
		var bounds: AABB = model.mesh.get_aabb()
		if not entries.is_empty(): width += 1.5
		entries.append({"kind": id, "position": Vector3(-width - bounds.end.x, Document.Ground.LEVEL, 0)})
		width += bounds.size.x
		height = maxf(height, bounds.end.y)
		depth = maxf(depth, bounds.size.z)
		print("TREE_CARD ", id, " ", bounds.size)
	_expect(entries.size() == 4, "All four city trees for capture")
	for entry: Dictionary in entries: entry.position.x += width * .5
	Street.build_game(stage, entries, templates)
	var aspect := float(root.size.x) / root.size.y
	camera.fov = 24
	var distance := maxf(width / aspect, height) * .555 / tan(deg_to_rad(camera.fov) * .5) + depth * .27
	camera.look_at_from_position(Vector3(0, 3.5, -distance), Vector3(0, height * .47, 0))
	camera.make_current()
	light.follow(camera, [], null)
	for i in 16: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_expect(image != null and image.save_png(output + "/trees.png") == OK, "Capture the tree lineup")
	print("TREE_CARD ", output, "/trees.png")

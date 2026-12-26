extends SceneTree

const District := preload("res://scripts/game/session/district.gd")
const Details := District.Details
const Doc := District.Document
const Lod := District.BuildingLod

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, message: String) -> void:
	checks += 1
	if not passed:
		errors.append(message)
		push_error(message)


func _prop_ranges() -> void:
	var doc := Doc.new()
	var layer := Details.new(doc.catalog, doc._facades, Lod.new(true))
	root.add_child(layer)
	var scenes: Dictionary[String, PackedScene] = {}
	var anchors := {}
	for id: String in ["marina_streetlamp", "bayline_chainlink_fence", "palisade_bench", "egret_guard_tower"]:
		var size := .82 if id == "marina_streetlamp" else 1.0
		var anchor := layer.place({"id": id}, Transform3D.IDENTITY.scaled(Vector3.ONE * size), scenes)
		_check(anchor != null, "Use a catalog placement for " + id)
		if not anchor:
			layer.free()
			return
		layer.add_child(anchor)
		anchors[id] = anchor
	var lamp: Details.Anchor = anchors.marina_streetlamp
	var lens := lamp.get_node("MarinaLens")
	var body := lamp.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
	var tower: Details.Anchor = anchors.egret_guard_tower
	_check(tower.far and not tower.far.visibility_range_end, "Keep the guard tower on the horizon")
	var limit := lamp.far.visibility_range_end
	var margin := lamp.far.visibility_range_end_margin
	var reach := preload("res://scripts/world/coastal_lighting.gd").LAMP_DISTANCE
	_check(margin > 0 and limit < 350.0 and limit - margin > reach + lamp.model.extent.y,
			"The smallest Marina stays visible throughout its lighting radius")
	for visit in 2:
		layer.stream_at(Vector3.ZERO, true)
		var loaded := lamp.close.get_node("DistantProp") as MeshInstance3D
		_check(loaded.visibility_range_end == limit and loaded.visibility_range_end_margin == margin
				and loaded.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED,
				"Switch between loaded and remote lamp meshes with the same hysteresis")
		var fence := anchors.bayline_chainlink_fence.close.get_node("DistantProp") as MeshInstance3D
		var bench := anchors.palisade_bench.close.get_node("DistantProp") as MeshInstance3D
		_check(bench.visibility_range_end >= 75 and bench.visibility_range_end < 110
				and fence.visibility_range_end > bench.visibility_range_end and fence.visibility_range_end < 180,
				"Linked fences reach farther than low seats")
		layer.stream_at(Vector3(1200, 0, 1200), true)
		_check(layer.resident == 0 and lamp.far.visible and lamp.far.visibility_range_end == limit
				and lens.is_inside_tree() and body.is_inside_tree(), "Retain the light marker and body across unload")
	layer.free()


func _static_parts() -> void:
	const Street := District.Catalog.Streetscape
	const Plants := District.Catalog.PLANTS
	var doc := Doc.new()
	var row := {"id": "concert_reel_case", "pose": Transform3D(Basis(Vector3.UP, .47), Vector3(240, 0, 68))}
	var cargo := doc.catalog.instantiate_object(row.id)
	root.add_child(cargo)
	Street.configure_game_object(cargo, row.id, Plants, true)
	_check(cargo.get_node(^"concert_reel_case/Extension").visibility_range_end == 0.,
			"A job instance of the same model keeps its original visibility")
	cargo.free()
	var item := doc._build_object(0, row, [], {}, true)
	root.add_child(item)
	var meshes := item.find_children("*", "MeshInstance3D", true, false)
	var body := item.find_child("StreetCollision", true, false) as StaticBody3D
	var camera := Camera3D.new()
	root.add_child(camera)
	_check(meshes.size() == 2 and body and body.get_shape_owners().size() == 4, "Keep the real case, reel and hull")
	var main := meshes[0] as MeshInstance3D
	var reel := meshes[1] as MeshInstance3D
	var source := main.mesh
	Street.configure_game_object(item, row.id, Plants)
	_check(main.visibility_range_end == 0., "Small plans keep the original multipart asset")
	var marker := Marker3D.new()
	item.add_child(marker)
	Street.configure_game_object(item, row.id, Plants, true)
	_check(main.visibility_range_end == 0., "An attached marker protects the whole placement")
	marker.free()
	var pose := reel.transform
	reel.position.x += 8.
	Street.configure_game_object(item, row.id, Plants, true)
	_check(reel.visibility_range_end == 0., "A wide assembly of small parts keeps its original range")
	reel.transform = pose
	Street.configure_game_object(item, row.id, Plants, true)
	var center := main.global_transform * main.custom_aabb.get_center()
	_check(center.is_equal_approx(reel.global_transform * reel.custom_aabb.get_center())
			and main.visibility_range_end == reel.visibility_range_end and main.visibility_range_end_margin > 0.,
			"Case and contents switch together using the combined bounds")
	# Headless has no draw counters. Check the actual renderer ranges from
	# two distances on the same sight line, well outside the hysteresis band.
	for distance: float in [5., 650., 5.]:
		camera.look_at_from_position(center + Vector3.BACK * distance, center)
		var margin := main.visibility_range_end_margin
		var limit := main.visibility_range_end
		_check(camera.is_position_in_frustum(center) and (distance < limit - margin if distance < 10.
				else limit > 0. and distance > limit + margin), "Switch a static case at %d m" % distance)
	_check(main.mesh == source and body.is_inside_tree() and body.get_shape_owners().size() == 4,
			"Only instance visibility changes, leaving shared meshes and the physical case intact")
	item.free()
	camera.free()


func _overloaded_queue() -> void:
	var doc := Doc.new()
	var layer := Details.new(doc.catalog, doc._facades, Lod.new(true))
	root.add_child(layer)
	var scenes: Dictionary[String, PackedScene] = {}
	var first := Vector3(48, 0, 48)
	var next := Vector3(2016, 0, 48)
	var old: Array[Details.Anchor] = []
	var near: Details.Anchor
	for x: float in [first.x, next.x - 48, next.x + 144]:
		for i in (12 if x > next.x else 8):
			var pose := Transform3D(Basis.IDENTITY, Vector3(x, 0, 36 + i * 2))
			var item := layer.place({"id": "palisade_bench"}, pose, scenes)
			layer.add_child(item)
			if x == first.x:
				old.append(item)
			elif x < next.x:
				near = item
	layer.stream_at(first, true)
	layer._refresh(next)
	_check(layer._load.size() == 2 and layer._drop.size() == 1, "Queue the next street and retire the first")
	# An expired deadline models an overloaded frame without measuring CPU time.
	for i in old.size():
		layer._process_queues(0)
		if i == 0:
			_check(near.close and old.any(func(item: Details.Anchor) -> bool: return not item.close),
					"Mount the urgent cell and start releasing the old one immediately")
	_check(not layer._load.is_empty() and layer._drop.is_empty()
			and old.all(func(item: Details.Anchor) -> bool: return not item.close),
			"Evict the previous street even while the prefetch queue stays busy")
	layer.stream_at(first, true)
	_check(layer.resident == old.size() and not near.close, "Restore the first street after changing direction")
	layer.free()


func _facade_state(building: Node3D) -> Array:
	var result := []
	for part: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		var materials := []
		for i in part.mesh.get_surface_count():
			materials.append(part.get_surface_override_material(i))
		result.append([part.mesh, part.transform, part.layers, part.cast_shadow, part.gi_mode,
				part.visibility_parent, part.visibility_range_begin, part.visibility_range_begin_margin,
				part.visibility_range_end, part.visibility_range_end_margin, part.is_visible_in_tree(),
				materials, part.get_meta(&"_facade_paint", {}), part.get_meta(&"_window_finishes", {})])
	return result


func _facade_template() -> void:
	var source: GDScript = District.Catalog
	var window_script: GDScript = source.get_script_constant_map().get(&"WindowLighting")
	var doc := Doc.new()
	var lod := Lod.new(true)
	var layer := Details.new(doc.catalog, doc._facades, lod)
	root.add_child(layer)
	var scenes: Dictionary[String, PackedScene] = {}
	var pose := Transform3D(Basis(Vector3.UP, .27), Vector3(837, 0, 144)).scaled_local(Vector3.ONE * 1.18)
	var shop := layer.place({"id": "paper_nautilus", "facade": "clay"}, pose, scenes)
	layer.add_child(shop)
	var template := shop.model.facade.get_state()
	_check(template.get_node_count() == 1 and template.get_node_type(0) == &"MeshInstance3D",
			"Only the painted visual is instantiated on approach")
	# The original shop uses the catalog path, including its material overrides.
	var original := doc.catalog.instantiate_object("paper_nautilus", false, scenes)
	original.transform = pose
	_check(doc._facades.apply(original, "paper_nautilus", "clay"), "Prepare the reference paint")
	lod.attach(original)
	root.add_child(original)
	scenes.clear()
	var windows: RefCounted
	if window_script:
		windows = window_script.new()
		windows.set_storefronts(true)
		windows._dress_shop(original)
	for visit in 2:
		layer.stream_at(pose.origin, true)
		var fresh := shop.close
		_check(fresh.find_children("*", "CollisionObject3D", true, false).is_empty()
				and shop.find_children("*", "StaticBody3D", true, false).size() == 1,
				"Never rebuild the street collision in CloseDetail")
		# Headless has no global evening host. Drive the real glass, stock and
		# occupied-window passes ourselves, including a return at dusk.
		if windows:
			_check(layer._register_facade.is_valid() and fresh.is_in_group(windows.GROUP) == original.is_in_group(windows.GROUP),
					"Use the catalog lighting registration in the active renderer")
			windows._dress_shop(fresh)
			windows.set_sun_height(.18, .72)
			windows.display(original, layer)
			windows.display(fresh, layer)
			_check(fresh.has_node(^"OccupiedWindows") and fresh.has_node(^"NearShadows")
					and fresh.get_child(0).has_meta(&"_window_finishes") and not windows._stock.is_empty(),
					"Keep storefront glass, merchandise, lighting and the near shadow pass")
			_check(_facade_state(fresh) == _facade_state(original),
					"Match the original layers, materials, transforms and shadow distances at dusk")
			windows.set_sun_height(.9, 0.0)
			windows.display(original, layer)
			windows.display(fresh, layer)
		_check(_facade_state(fresh) == _facade_state(original), "Restore the same shop in daylight")
		layer.stream_at(Vector3.UP * 3000, true)
		_check(not is_instance_valid(fresh) and shop.far.visible, "Release the near visual and its light pass")
	original.free()
	layer.free()


func _window_band() -> void:
	var doc := Doc.new()
	var layer := Details.new(doc.catalog, doc._facades, Lod.new(true))
	root.add_child(layer)
	var scene: GDScript = District.Catalog
	var script: GDScript = scene.get_script_constant_map().get(&"WindowLighting")
	var scenes: Dictionary[String, PackedScene] = {}
	var near := Vector3(48, 0, 48)
	var mid := near + Vector3.RIGHT * 500.0
	var shops: Array[Details.Anchor] = []
	for i in Details.MIN_RELEASE * 2:
		var pose := Transform3D(Basis(Vector3.UP, .24), near + Vector3.BACK * i)
		var shop := layer.place({"id": "paper_nautilus", "facade": "clay"}, pose, scenes)
		layer.add_child(shop)
		shops.append(shop)
	var first := shops[0]
	var marker := Marker3D.new()
	first.add_child(marker)
	var body := first.find_children("*", "StaticBody3D", true, false)[0]
	layer.stream_at(mid, true)
	_check(layer.resident == 0 and first.far.is_visible_in_tree() and not first.close,
			"Keep only the permanent skyline at 500 metres")
	if not script:
		_check(not first.window, "No extra proxies in a catalog without evening windows")
		layer.free()
		return
	var windows: RefCounted = script.new()
	var entry := first.window
	if not entry:
		_check(false, "Register the distant window source")
		layer.free()
		return
	var source := entry.get_child(0) as MeshInstance3D
	_check(source.mesh == first.model.mesh and not source.visible
			and source.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and source.gi_mode == GeometryInstance3D.GI_MODE_DISABLED, "Window source is shared and submits no geometry")
	windows._dress_shop(entry)
	windows.set_sun_height(.18, .72)
	windows.display(entry, layer)
	var panes := entry.get_node(^"OccupiedWindows") as Node3D
	var expected := _facade_state(panes)
	paused = true
	for height: float in [.92, .18]:
		windows.set_sun_height(height, 1.0 - height)
		windows.display(entry, layer)
		_check(panes.visible == (height < .5) and first.window == entry and not first.close,
				"Scrub the paused clock without mounting any street geometry")
	paused = false
	root.remove_child(layer)
	root.add_child(layer)
	_check(_facade_state(panes) == expected, "Restore the lit facade after a flight")
	layer.stream_at(near, true)
	windows.display(first.close, layer)
	_check(not is_instance_valid(entry) and not first.far.visible
			and _facade_state(first.close.get_node(^"OccupiedWindows")) == expected,
			"Preserve the window pass when the detailed shop replaces the proxy")
	# Interrupt each of the near and window queues, then reverse direction.
	for next: Vector3 in [mid, near, Vector3.UP * 3500., mid, near]:
		layer._refresh(next)
		layer._process_queues(0)
		for shop in shops:
			var distant := 0
			for mesh: MeshInstance3D in shop.find_children("*", "MeshInstance3D", true, false):
				if mesh.is_visible_in_tree() and mesh.mesh == shop.model.distant:
					distant += 1
			_check(distant == 1 and not (shop.close and shop.window)
					and (next != mid or shop.close or shop.window), "One visible skyline through an interrupted handoff")
	layer.stream_at(Vector3.UP * 3500., true)
	_check(not first.window and not first.close and marker.get_parent() == first and body.is_inside_tree(),
			"Retire both bands without disturbing attachments or physics")
	layer.free()


func _run() -> void:
	_prop_ranges()
	_static_parts()
	_overloaded_queue()
	_facade_template()
	_window_band()
	var district := District.new()
	root.add_child(district)
	district.add_child(district.ground)
	var doc := district.plan
	var layer := Details.new(doc.catalog, doc._facades, Lod.new(true))
	doc.details = layer
	district.add_child(layer)
	var block := Vector3(-1800, 0, 1900)
	var other := Vector3(1720, 0, -1800)
	var rows := [
		["palisade_bench", block, 1.0], ["marina_streetlamp", block + Vector3.RIGHT * 18, 1.4],
		["paper_nautilus", block - Vector3.RIGHT * 30, 1.18],
		["centro_cafe_terrace", other, .82], ["corte_mirto", other + Vector3.LEFT * 40, 1.3],
	]
	for e: Array in rows:
		var record := {"id": e[0], "pose": Transform3D(Basis(Vector3.UP, .41), e[1]), "scale": e[2]}
		if e[0] == "paper_nautilus":
			record.facade = "clay"
		doc.objects.append(record)
	_check(doc.bind_stage(district) == OK, "Bind a playable street without a camera")
	_check(layer.streamed == rows.size() and layer.resident == 0, "Start with static bodies and distant views")
	var geometry := District.DistrictGeometry.new()
	geometry.prepare(doc)
	var first := doc.node_for("object", 0) as Details.Anchor
	var lamp := doc.node_for("object", 1) as Details.Anchor
	var shop := doc.node_for("object", 2) as Details.Anchor
	if not first or not lamp or not shop:
		geometry.free()
		district.free()
		quit(1)
		return
	_check(not first.far and first.get_child_count() == 1, "No hidden full mesh for a distant bench")
	_check(lamp.has_node("MarinaLens") and lamp.get_node("MarinaLens").is_in_group(&"road_kit_lamp"),
			"The night lamp index keeps its original marker")
	_check(shop.far and shop.far.visible and not shop.model.paint.is_empty(), "Keep the painted skyline")
	_check(shop.find_children("*", "OccluderInstance3D", true, false).size() == 1,
			"The distant building keeps its original occlusion faces")
	var bodies: Array[Node] = []
	for i in rows.size():
		var anchor := doc.node_for("object", i) as Details.Anchor
		var ref := doc.catalog.instantiate_object(rows[i][0])
		_check(anchor.transform == Doc._render_pose(doc.objects[i]), "Preserve the complete placement")
		_check(not doc.catalog.bounds(rows[i][0], anchor).size.is_zero_approx(), "An unloaded item retains its bounds")
		var body := anchor.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
		bodies.append(body)
		var original := ref.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
		var relative := original.transform
		if original.get_parent() != ref:
			relative = original.get_parent_node_3d().transform * relative
		_check(body.get_shape_owners().size() == original.get_child_count(), "Keep every collision shape")
		for j in original.get_child_count():
			var owner: int = body.get_shape_owners()[j]
			var source := original.get_child(j) as CollisionShape3D
			_check(body.shape_owner_get_shape(owner, 0) == source.shape and
					(body.transform * body.shape_owner_get_transform(owner)).is_equal_approx(relative * source.transform),
					"Preserve each local collision and material")
		ref.free()
	layer.stream_at(block, true)
	_check(layer.resident == 3 and shop.close and not shop.far.visible, "Prepare just the arriving block")
	var front := shop.close.get_child(0) as MeshInstance3D
	_check(front and front.has_meta(&"_facade_paint") and front.get_node(front.visibility_parent).name == &"StreetBuilding",
			"Restore the painted source and street hierarchy")
	var far := shop.close.get_node(^"DistantBuilding") as MeshInstance3D
	_check(far.mesh == shop.far.mesh and is_equal_approx(far.visibility_range_begin,
			(Lod.DISTANT_DISTANCE + shop.model.radius) * 1.18), "Match the scaled distant threshold")
	for i in shop.far.mesh.get_surface_count():
		_check(shop.far.get_surface_override_material(i) == far.get_surface_override_material(i),
				"Share the same distant finish on both sides of the boundary")
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.position = other
	district._process(0.0)
	_check((doc.node_for("object", 3) as Details.Anchor).close != null,
			"A different current camera can arrive before the player")
	layer.stream_at(other, true)
	_check(layer.resident == 2 and not shop.close and shop.far.visible, "Release the old close views")
	for i in rows.size():
		_check(bodies[i].is_inside_tree() and doc.node_for("object", i).is_ancestor_of(bodies[i]),
				"Remote interactions still refer to the same physics body")
	layer.stream_at(other + Vector3.UP * 3800.0, true)
	_check(not layer.resident, "An overview does not load ground-level detail")
	layer.stream_at(block, true)
	var last := first.close
	first.hide()
	_check(not last.is_visible_in_tree(), "The interaction owner also controls the close visual")
	first.free()
	_check(layer.resident == 2, "A removed placement stops counting before the next camera move")
	layer.stream_at(other, true)
	layer.stream_at(block, true)
	_check(layer.resident == 2 and not is_instance_valid(last) and lamp.close and shop.close,
			"A removed prop never returns")
	camera.free()
	geometry.free()
	district.free()
	await process_frame
	print("BLOCK_DETAILS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

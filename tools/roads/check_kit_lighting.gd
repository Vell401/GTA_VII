extends SceneTree

const Layout := preload("res://scripts/roads/kit_layout.gd")
const Lights := preload("res://scripts/roads/kit_lighting.gd")
const Coastal := preload("res://scripts/world/coastal_lighting.gd")
const Parts := preload("res://scripts/roads/road_parts.gd")
const OUTPUT := "res://.godot/road-kit-qa/lighting"
var errors: Array[String] = []
var pole_count := 0
var tunnel_count := 0
var drawn_profiles := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	if not valid:
		errors.append(message)
		push_error(message)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	await _catalog()
	_spacing()
	await _exported_lights()
	print("ROAD_KIT_LIGHTS ", JSON.stringify({"models": Parts.PARTS.size(), "drawn_profiles": drawn_profiles, "pole_contacts": pole_count,
			"tunnel_lenses": tunnel_count, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _catalog() -> void:
	var layout := Layout.new()
	# Individual interchanges can span over 530 m before rotation.
	var cell := 780.0
	for id: String in Parts.PARTS:
		var i := layout.pieces.size()
		var pose := Transform3D(Basis(Vector3.UP, .19 * (i % 5)), Vector3(i % 8 * cell, 0, (i >> 3) * cell))
		layout.pieces.append({"id": id, "pose": pose})
	for profile: String in Layout.RoadCurve.TEMPLATES:
		var i := layout.pieces.size()
		var pose := Transform3D(Basis(Vector3.UP, .34), Vector3(i % 8 * cell, 0, (i >> 3) * cell))
		var course := {"profile": profile, "a": [20, 0], "b": [39, 18], "end": [64, 0 if profile == "canal" else 3.2, 19], "reverse": true}
		_check(layout.add_piece("drawn", pose, course) >= 0, profile + " custom curve")
		drawn_profiles += 1
	var city := layout.scene_root()
	_check(city != null, "All catalog models load")
	if not city:
		return
	root.add_child(city)
	await physics_frame
	await physics_frame
	var fittings := city.get_node("RoadLighting/Fixtures")
	var exclude: Array[RID] = []
	for body: StaticBody3D in fittings.find_children("*", "StaticBody3D", true, false):
		exclude.append(body.get_rid())
	var pieces_lit := {}
	var space := city.get_world_3d().direct_space_state
	for fixture: Node3D in fittings.get_children():
		var i := int(fixture.get_meta("road_piece"))
		var id: String = layout.pieces[i].id
		if id == "drawn":
			id += "/" + str(layout.pieces[i].curve.profile)
		pieces_lit[i] = true
		if fixture is Marker3D:
			_check(fixture.is_in_group(&"road_kit_day_lamp"), id + " day tunnel emitter")
			tunnel_count += 1
			continue
		if fixture.scene_file_path == Lights.TunnelStrip.resource_path:
			var top := fixture.global_position
			var mount := space.intersect_ray(PhysicsRayQueryParameters3D.create(top - Vector3.UP * .12, top + Vector3.UP * .12))
			_check(not mount.is_empty() and absf(mount.position.y - top.y) < .035, id + " luminaire mounted on soffit")
			tunnel_count += 1
			continue
		var foot := fixture.global_position
		if fixture.scene_file_path == Lights.Marina.resource_path:
			foot = fixture.to_global(Vector3(0, 0, Lights.MARINA_MAST_Z))
		var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * .32, foot - Vector3.UP * .35)
		ray.exclude = exclude
		var hit := space.intersect_ray(ray)
		_check(not hit.is_empty() and absf(foot.y - hit.position.y) < .064,
				"%s pole on sidewalk at %s" % [id, layout.pieces[i].pose.affine_inverse() * foot])
		pole_count += 1
	for i in layout.pieces.size():
		var item := layout.pieces[i]
		if item.id == "northspan_crossing":
			var original: Node = city.get_child(i)
			_check(original.get_node("Lanterns").get_child_count() == 12 and not pieces_lit.has(i), "Original Northspan")
		else:
			_check(pieces_lit.has(i), item.id + " has lighting")
	city.free()


func _spacing() -> void:
	var parent := Node3D.new()
	var pieces := []
	for i in 12:
		# Six-metres modules alternate orientation, just as when attached by their far port.
		var reverse := i % 2 == 1
		var x := 6.0 * (i + 1 if reverse else i)
		pieces.append({"id": "test", "pose": Transform3D(Basis(Vector3.UP, PI if reverse else 0.0), Vector3(x, 0, 0))})
	var routes := func(_piece: Dictionary) -> Array:
		return [{"points": [[0, 0, 0], [6, 0, 0]], "half_width": 2.4, "kind": "path"}]
	Lights.rebuild(parent, pieces, routes)
	var fixtures := parent.get_node("RoadLighting/Fixtures").get_children()
	_check(fixtures.size() == 5, "Twelve short modules share spacing")
	var xs := PackedFloat32Array()
	for prop: Node3D in fixtures:
		var foot := prop.transform * Vector3(0, 0, Lights.MARINA_MAST_Z)
		_check(is_equal_approx(foot.z, 2.0), "Continuous physical side after reversed sockets")
		xs.append(foot.x)
	xs.sort()
	for i in range(1, xs.size()):
		_check(absf(xs[i] - xs[i - 1] - 14.4) < .01, "Regular physical spacing")
	parent.free()


func _active(pool: Coastal) -> Array:
	return pool._lamps.filter(func(lamp: SpotLight3D) -> bool: return lamp.visible and lamp.light_energy > 0.0)


func _exported_lights() -> void:
	var layout := Layout.new()
	for item: Array in [["avenue_straight_32", 0], ["street_straight_32", 40], ["street_tunnel_straight_32", 80],
			["stack_interchange", 360]]:
		layout.add_piece(item[0], Transform3D(Basis.IDENTITY, Vector3(0, 0, item[1])))
	var path := OUTPUT + "/export.tscn"
	_check(layout.export_scene(path) == OK, "Save network with fixtures")
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	_check(packed != null, "Reopen exported network")
	if not packed:
		return
	var content := packed.instantiate() as Node3D
	content.position = Vector3(107, 11, -32)
	content.rotation.y = .51
	root.add_child(content)
	var camera := Camera3D.new()
	content.add_child(camera)
	camera.position = Vector3(4, 1.65, 80)
	camera.rotation.y = -PI * .5
	camera.make_current()
	await process_frame
	await process_frame
	var network = content.get_node("RoadLighting")
	var pool: Coastal = network._standalone
	_check(is_instance_valid(pool), "Standalone world has one fixture pool")
	if not pool:
		content.free()
		return
	_check(pool.find_children("*", "WorldEnvironment", true, false).is_empty(), "Standalone preserves host environment")
	pool._process(.2)
	var lit := _active(pool)
	_check(lit.size() == 4, "Four daylight tunnel fixtures")
	for lamp: SpotLight3D in lit:
		_check(absf(content.to_local(lamp.global_position).z - 80.0) < 6.1, "Pool follows exported transform")
	var isolated := SubViewport.new()
	isolated.own_world_3d = true
	root.add_child(isolated)
	var other := packed.instantiate() as Node3D
	isolated.add_child(other)
	var other_eye := Camera3D.new()
	other.add_child(other_eye)
	other_eye.position = Vector3(6, 1.65, 80)
	other_eye.make_current()
	await process_frame
	var other_pool: Coastal = other.get_node("RoadLighting")._standalone
	_check(other_pool != null and other_pool != pool, "Independent viewport world")
	if other_pool:
		other_pool._process(.2)
		_check(_active(other_pool).size() == 4, "External worlds do not contribute lights")
	var climate := Coastal.new()
	content.add_child(climate)
	climate.follow(camera, [], null)
	await process_frame
	_check(network._standalone == null, "Full city pool takes over this world")
	climate.set_evening(true)
	await process_frame
	climate._process(.2)
	lit = _active(climate)
	_check(lit.size() > 4 and lit.size() <= (Coastal.MAX_LAMPS if climate._forward_plus else 6), "Evening street and tunnel budget")
	_check(network._lightmap.copies.size() == layout.pieces.size(), "Every exported road receives distant evening light")
	_check_pool_grid(network._lightmap.copies[0].get_parent())
	# Visiting a port takes the district out of the tree and brings the
	# same nodes back without a second _ready or a change of time.
	root.remove_child(content)
	await process_frame
	_check(network._lightmap.copies.is_empty(), "Release the road lightmaps outside the city")
	root.add_child(content)
	await process_frame
	_check(network._lightmap.copies.size() == layout.pieces.size()
			and network._lightmap.copies.all(func(copy: MeshInstance3D) -> bool: return copy.is_visible_in_tree()),
			"Restore evening light on every road when returning to the city")
	camera.position = Vector3(0, 1.65, 360)
	climate._process(.2)
	var soffit := false
	for lamp: SpotLight3D in _active(climate):
		var local := content.to_local(lamp.global_position)
		_check(local.y < 10.0, "Upper carriageway sources excluded below deck")
		soffit = soffit or absf(local.y - 6.451) < .02
	_check(soffit, "Soffit fitting illuminates lower passage")
	camera.position = Vector3(4, 1.65, 80)
	climate.set_evening(false)
	await process_frame
	climate._process(.2)
	_check(_active(climate).size() == 4, "Switch back to daylight tunnel lights")
	for copy: MeshInstance3D in network._lightmap.copies:
		_check(not copy.visible, "Distant light switched off in daylight")
	content.free()
	isolated.free()


func _check_pool_grid(deck: MeshInstance3D) -> void:
	# Work in the rotated, translated network. Alternate between opposite
	# ends to catch changes of order when walking the spatial buckets.
	var box := deck.mesh.get_aabb()
	var sources: Array[Dictionary] = []
	for i in 200:
		sources.append({"at": deck.to_global(Vector3(i * 32, 0, -1800)), "radius": 15.0})
	var expected: Array[Dictionary] = []
	for offset in [13.0, -12.0, 0.0, -9.0, 18.0]:
		var point := box.get_center()
		point.x = (box.end.x if offset > 0 else box.position.x) + offset
		expected.append({"at": deck.to_global(point), "radius": 15.0})
	sources.append_array(expected)
	var grid := Lights.Lightmap.PoolGrid.new(sources)
	_check(grid.nearby(deck) == expected, "Keep adjacent light pools in source order and skip distant streets")

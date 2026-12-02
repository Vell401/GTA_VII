extends SceneTree
# Run with Godot --headless --path . --script res://tools/check_city_streaming.gd
const Stream := preload("res://scripts/world/city_streamer.gd")
const Layout := preload("res://scripts/world/city_layout.gd")
const Outer := preload("res://scripts/districts/outer_landmarks.gd")
const Luxury := preload("res://scripts/districts/luxury_district.gd")
const Waterfront := preload("res://scripts/districts/waterfront.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Bluff := preload("res://scripts/districts/lomas_bluff.gd")
const Site := preload("res://scripts/world/estate_site.gd")
const Props := preload("res://scripts/streetscape/streetscape_builder.gd")
const Buildings := preload("res://scripts/buildings/building_builder.gd")
const Traffic := preload("res://scripts/life/traffic.gd")
const Explorer := preload("res://scripts/player/explorer.gd")
var errors: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_verify_house_meshes()
	var layout := Layout.generate()
	Outer.prepare(layout)
	Luxury.prepare(layout)
	layout.home_garage = Site.garage_bay()
	var scene := Node3D.new()
	root.add_child(scene)
	Terrain.build(scene)
	Waterfront.prepare(layout)
	Layout.plant_aster_avenue(layout.props)
	Bluff.plant_rim(layout, Terrain.surface_at, Terrain.coast_distance, Luxury._occupied)
	var stream := Stream.new()
	scene.add_child(stream)
	var houses: Array = layout.lots.filter(func(lot: Dictionary) -> bool: return lot.kind == "house")
	var building_report := Buildings.build(scene, houses, stream)
	var props := Props.build(scene, layout.props, stream)
	var explorer := Explorer.new()
	scene.add_child(explorer)
	var traffic := Traffic.new()
	scene.add_child(traffic)
	var cars := traffic.setup(layout, explorer, stream)
	var garage := traffic.find_child("GarageSundial", true, false) as CollisionShape3D
	_expect(garage != null and cars.garage_car == "sundial", "Garage collider or catalog model missing")
	var start := Vector3(-200, 8, -780)
	var end := Vector3(2040, 40, 1000)
	var empty := stream.report()
	_expect(empty.total_house_facades == houses.size(), "Missing or duplicate residential detail recipe")
	_expect(building_report.house_detail_triangles > 2 * building_report.house_shell_triangles, "Far shells do not reduce enough triangles")
	_expect(empty.active_instances == 0 and stream.get_child_count() == 0, "Allocated distant detail before first focus")
	stream.warm_at(start)
	var first := _inventory(stream)
	var first_frame := stream.report()
	var witness := weakref(stream.get_child(0)) as WeakRef
	var buffer := weakref((stream.get_child(0).get_child(0) as MultiMeshInstance3D).multimesh) as WeakRef
	_expect(first.instances == first_frame.active_instances and first.instances > 0, "Renderer allocation count disagrees")
	_expect(first.labels > 0, "Sign labels missing in core")
	stream.advance(end, 1.0 / 60)
	_expect(witness.get_ref() == null and buffer.get_ref() == null, "Old nodes or MultiMeshes survived teleport")
	stream.warm_at(end)
	_expect(stream.report().active_instances < empty.total_instances, "All instances resident")
	# Comparable return after the hysteresis band has been completely crossed.
	stream.warm_at(start)
	_expect(_inventory(stream) == first, "Return changed buffer capacity or label content")
	var maximum_frame := 0
	for pass_index in 4:
		var offset := 0.0
		while offset < start.distance_to(end):
			var t := offset / start.distance_to(end)
			var at := start.lerp(end, t if pass_index % 2 == 0 else 1.0 - t)
			var before: int = stream.report().built_batches
			stream.advance(at, 1.0 / 60)
			var now := stream.report()
			maximum_frame = maxi(maximum_frame, now.built_batches - before)
			_expect(now.queue_cells <= now.queue_bound and stream.get_child_count() == now.active_cells, "Queue or node limit exceeded")
			offset += 442.0 / 60.0
	stream.warm_at(start)
	var final := stream.report()
	_expect(maximum_frame <= Stream.MAX_BATCHES_PER_FRAME, "Frame batch limit exceeded")
	_expect(final.peak_instances < final.total_instances and final.evictions > 0, "No residency reduction")
	_expect(final.peak_house_facades > 0 and final.peak_house_facades < houses.size(), "All residential detail loaded during flight")
	_expect(final.peak_cells < final.total_cells and final.queue_cells == 0, "No spatial reduction or unfinished return")
	_expect(_inventory(stream).instances == final.active_instances, "Leaked or missing active transforms")
	print("STREAM_CHECK ", JSON.stringify({"errors": errors, "catalog_props": props.placed, "cars": cars, "residential": building_report,
		"downtown": first_frame, "downtown_draws": first, "flight_mps": 442, "legs": 4,
		"max_batches_per_step": maximum_frame, "result": final}))
	scene.free()
	quit(0 if errors.is_empty() else 1)

func _inventory(stream: Node3D) -> Dictionary:
	var instances := 0
	var batches := 0
	var labels := PackedStringArray()
	for cell in stream.get_children():
		for item in cell.get_children():
			if item is MultiMeshInstance3D:
				instances += item.multimesh.instance_count
				batches += 1
			elif item is Label3D:
				labels.append(item.text)
	labels.sort()
	return {"instances": instances, "batches": batches, "labels": labels.size(), "caption_hash": hash(labels)}

func _expect(condition: bool, message: String) -> void:
	if not condition and message not in errors:
		errors.append(message)

func _verify_house_meshes() -> void:
	for variant in Buildings.HOUSE_VARIANTS:
		var size := Layout._house_size(variant)
		var original := Buildings.Geometry.new()
		var shell := Buildings.Geometry.new()
		var details := Buildings.Geometry.new()
		Buildings._house(original, variant, size)
		Buildings._house(shell, variant, size, details)
		_expect(original.solids == shell.solids and details.solids.is_empty(), "Residential collision changed")
		var before := {}
		var after := {}
		_count_faces(original.finish(null), before)
		_count_faces(shell.finish(null), after)
		_count_faces(details.finish(null), after)
		_expect(before == after, "House %d has a missing, recolored or overlapping triangle" % variant)

func _count_faces(mesh: ArrayMesh, counts: Dictionary) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for base in range(0, indices.size(), 3):
		var face := []
		for offset in 3:
			var i := indices[base + offset]
			face.append(vertices[i])
			face.append(colors[i])
		counts[face] = 1 + int(counts.get(face, 0))

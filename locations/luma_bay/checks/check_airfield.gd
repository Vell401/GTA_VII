extends SceneTree

## Carry a wheel across the thresholds, the edges and the taxiway. An
## approach light, a hold sign or its collision must not intrude here.
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Field := preload("res://locations/luma_bay/airfield/juniper_airfield.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := Catalog.new()
	var field := catalog.instantiate_object(Catalog.AIRFIELD_ID) as StaticBody3D
	field.position = Vector3(-1180, 0, 1740)
	root.add_child(field)
	var mesh := (field.get_node("Runway09_27") as MeshInstance3D).mesh
	var errors: Array[String] = []
	if not catalog.bounds(Catalog.AIRFIELD_ID).is_equal_approx(mesh.get_aabb()):
		errors.append("Catalog footprint differs from runway limits")
	for i in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(i)
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for k in range(0, indices.size(), 3):
			var a := indices[k]
			var b := indices[k + 1]
			var c := indices[k + 2]
			var normal := (v[c] - v[a]).cross(v[b] - v[a]).normalized()
			if normal.dot(n[a]) < .6:
				errors.append("Surface %d, triangle %d faces away from its normal" % [i, k / 3])
				break
	await physics_frame
	await physics_frame
	var space := field.get_world_3d().direct_space_state
	var samples := 0
	for z: float in [Field.TAXI - 9, Field.TAXI, Field.TAXI + 9, Field.STRIP - 15, Field.STRIP, Field.STRIP + 15]:
		for x in range(-610, 611):
			var p := field.to_global(Vector3(x, Field.DECK, z))
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2, p + Vector3.DOWN)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.position.distance_to(p) > .0005 or hit.normal.y < .999:
				errors.append("Uneven wheel track at " + str(p))
				break
			samples += 1
	field.free()
	print("JUNIPER_AIRFIELD_CHECK ", JSON.stringify({"samples": samples, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

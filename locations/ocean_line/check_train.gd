extends SceneTree

## Check the same artwork in the world and the inspection window. An instance
## changing its destination or opening its doors must not modify shared meshes.
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Browser := preload("res://tools/asset_browser_catalog.gd")
const Inspection := preload("res://tools/asset_inspection.gd")
var issues: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := Catalog.new()
	var train := catalog.instantiate_object(Catalog.TRAIN_ID)
	root.add_child(train)
	var preview := Node3D.new()
	root.add_child(preview)
	var report := Inspection.new()
	for item in Browser.collect():
		if item.group == Browser.Group.TRANSIT and item.id == "ocean_line":
			item.assemble.call(preview)
			report.inspect(preview, item.source)
			break
	_check(report.source_path.ends_with("/ocean_line_train.glb") and report.source_bytes > 0,
			"Catalogue reports the model file")
	_check(report.triangle_counts.size() > 1 and report.triangle_counts.back() < report.triangle_counts.front(),
			"Imported mesh LODs")
	_check(preview.find_child("Horizon", true, false) == null, "Preview omits the distance duplicate")
	var distant := train.find_child("Horizon", true, false) as MeshInstance3D
	_check(distant != null and distant.visibility_range_begin > 0, "City instance uses distance geometry")
	var extents: Array[AABB] = []
	Catalog._collect_bounds(train, Transform3D.IDENTITY, extents)
	var bounds := catalog.bounds(Catalog.TRAIN_ID)
	for box in extents:
		if not bounds.grow(.003).encloses(box):
			_check(false, "Editor selection misses %s" % box)
	_check(train.find_children("*Bogie?", "MeshInstance3D", true, false).size() == 6,
			"Two bogies on each car")
	_check(train.find_children("*Interior", "MeshInstance3D", true, false).size() == 3,
			"Three furnished cars")
	_check_doors(train)
	if preview.get_child_count() == 1:
		_check_direction(train, preview.get_child(0))
	else:
		_check(false, "A single train in the catalogue")
	preview.free()
	train.free()
	print("OCEAN_LINE_CHECK ", JSON.stringify({"checks": checks, "errors": issues, "lod": report.triangle_counts}))
	quit(0 if issues.is_empty() else 1)


func _check_doors(train: Node3D) -> void:
	var leaves: Array[MeshInstance3D] = []
	for child in train.get_children():
		if child is MeshInstance3D and child.has_meta(&"closed_z"):
			leaves.append(child)
	_check(leaves.size() == 12, "Six pairs of sliding leaves")
	for platform in [1, -1]:
		for fraction in [0., .5, 1., 0.]:
			train.set_doors(fraction, platform)
			var openings := {}
			for leaf in leaves:
				var z: float = leaf.get_meta(&"closed_z")
				var center := snappedf(z, 10.05)
				var box := leaf.transform * leaf.get_aabb()
				var side := int(signf(leaf.position.x))
				var gap := absf(box.get_center().z - center) - .5 * box.size.z
				var expected: float = .857 * fraction if side == platform else 0.
				_check(absf(gap - expected) < .01 and maxf(absf(box.position.x), absf(box.end.x)) < 1.50,
						"Platform clearance %s at %.2f on side %d" % [leaf.name, fraction, platform])
				openings[Vector2i(roundi(center), side)] = true
			_check(openings.size() == 6, "One doorway on either side of each car")


func _check_direction(train: Node3D, preview: Node3D) -> void:
	var nose := train.find_child("LeadLights", true, false) as MeshInstance3D
	var tail := train.find_child("RearLights", true, false) as MeshInstance3D
	if not nose or not tail:
		_check(false, "Both driving ends have lights")
		return
	var white := nose.material_override
	var red := tail.material_override
	_check(white != null and red != null and white != red, "Separate headlamps and tail lamps")
	for reverse in [true, false]:
		train.set_reverse(reverse)
		_check(nose.material_override == (red if reverse else white) and
				tail.material_override == (white if reverse else red), "Lighting follows direction")
		for car in ["LeadShell", "CentreShell", "RearShell", "Horizon"]:
			var shell := train.find_child(car, true, false) as MeshInstance3D
			var other := preview.find_child("LeadShell" if car == "Horizon" else car, true, false) as MeshInstance3D
			if not shell or not other:
				_check(false, car + " geometry")
				continue
			var slot := (shell.mesh as ArrayMesh).surface_find_by_name("Destination")
			var other_slot := (other.mesh as ArrayMesh).surface_find_by_name("Destination")
			if slot < 0 or other_slot < 0:
				_check(false, car + " destination panel")
				continue
			var board := shell.get_active_material(slot) as BaseMaterial3D
			var fixed := other.get_active_material(other_slot) as BaseMaterial3D
			_check(board.uv1_offset.y == (.5 if reverse else 0.) and fixed.uv1_offset.y == 0.,
					car + " independent destination")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		issues.append(label)
		push_error(label)

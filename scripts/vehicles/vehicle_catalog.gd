extends RefCounted

const Library := preload("res://scripts/vehicles/vehicle_library.gd")
const CIVILIAN_IDS := ["mistral", "sundial", "tamarack"]
const FLEET_IDS := ["harbor_van", "sunline_taxi", "breakwater_pickup", "headland_crossover"]

static var _by_id: Dictionary[String, Dictionary] = {}
static var _ordered: Array[Dictionary] = []
static var _trim: ShaderMaterial


static func catalog() -> Array[Dictionary]:
	if _ordered.is_empty():
		_load_library()
	return _ordered.duplicate()


static func named(ids: Array) -> Array[Dictionary]:
	if _ordered.is_empty():
		_load_library()
	var result: Array[Dictionary] = []
	for id: String in ids:
		if _by_id.has(id):
			result.append(_by_id[id])
	return result


static func _load_library() -> void:
	_trim = ShaderMaterial.new()
	_trim.shader = preload("res://scripts/vehicles/coachwork.gdshader")
	for spec: Dictionary in Library.MODELS:
		var assembly := (spec.scene as PackedScene).instantiate()
		var body := _mesh(assembly, "Body")
		var wheel := _mesh(assembly, "Wheel")
		var distant := _mesh(assembly, "Distant")
		assembly.free()
		if body == null or wheel == null or distant == null:
			push_error("Missing vehicle mesh in " + String(spec.id))
			continue
		var enamel := ShaderMaterial.new()
		enamel.shader = preload("res://scripts/vehicles/enamel.gdshader")
		var base := (spec.paint as Color).srgb_to_linear()
		enamel.set_shader_parameter("parked_paint", Vector3(base.r, base.g, base.b))
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://scripts/vehicles/cabin_glass.gdshader")
		if spec.get("exposed_windscreen", false):
			glass.shader = preload("res://scripts/vehicles/open_windscreen.gdshader")
		glass.set_shader_parameter("roof_height", spec.height)
		# Retain the imported index buffers and the generated mesh LODs.
		for i in body.get_surface_count():
			var material := body.surface_get_material(i)
			match material.resource_name:
				"Paint":
					body.surface_set_material(i, enamel)
				"Trim":
					body.surface_set_material(i, _trim)
				"Glass":
					body.surface_set_material(i, glass)
		wheel.surface_set_material(0, _trim)
		distant.surface_set_material(0, _trim)
		var positions := PackedVector3Array()
		var bounds := body.get_aabb().merge(distant.get_aabb())
		var axles: Vector2 = spec.axles
		for z: float in [axles.x, axles.y]:
			for side: int in [-1, 1]:
				var mount := Vector3(side * float(spec.track) * 0.5, spec.radius, z)
				positions.append(mount)
				bounds = bounds.merge(Transform3D(Basis.IDENTITY, mount) * wheel.get_aabb())
		var model := spec.duplicate()
		model.merge({"body": body, "wheel": wheel, "distant": distant,
			"wheel_positions": positions, "local_bounds": bounds.grow(.05)})
		_by_id[spec.id] = model
	# The original seven retain their catalog indices. New entries follow in id order.
	var original := CIVILIAN_IDS + FLEET_IDS
	for id: String in original:
		if _by_id.has(id):
			_ordered.append(_by_id[id])
	for id: String in _by_id:
		if id not in original:
			_ordered.append(_by_id[id])


static func _mesh(scene: Node, title: String) -> ArrayMesh:
	var part := scene.find_child(title, true, false) as MeshInstance3D
	return part.mesh as ArrayMesh if part else null

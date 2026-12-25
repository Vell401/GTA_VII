extends RefCounted

const Library := preload("res://scripts/vehicles/vehicle_library.gd")
const CIVILIAN_IDS := ["mistral", "sundial", "tamarack"]
const FLEET_IDS := ["harbor_van", "sunline_taxi", "breakwater_pickup", "headland_crossover"]
const TRAFFIC_DETAIL_LENGTHS := 10.0

static var _by_id: Dictionary[String, Dictionary] = {}
static var _ordered: Array[Dictionary] = []
static var _trim: ShaderMaterial


static func catalog() -> Array[Dictionary]:
	if _ordered.is_empty():
		var ids := CIVILIAN_IDS + FLEET_IDS
		for spec: Dictionary in Library.MODELS:
			if spec.id not in ids:
				ids.append(spec.id)
		_ordered = named(ids)
	return _ordered.duplicate()


static func named(ids: Array) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	for id: String in ids:
		var record := model(id)
		if not record.is_empty():
			selected.append(record)
	return selected


static func model(id: String, scene: PackedScene = null) -> Dictionary:
	if _by_id.has(id):
		return _by_id[id]
	for spec: Dictionary in Library.MODELS:
		if spec.id == id:
			var source := scene if scene else load(spec.source) as PackedScene
			if not source:
				return {}
			var entry := _assemble(spec, source)
			if not entry.is_empty():
				_by_id[id] = entry
			return entry
	return {}


static func _assemble(spec: Dictionary, scene: PackedScene) -> Dictionary:
	if not _trim:
		_trim = ShaderMaterial.new()
		_trim.shader = preload("res://scripts/vehicles/coachwork.gdshader")
	var assembly := scene.instantiate()
	var body := _mesh(assembly, "Body")
	var wheel := _mesh(assembly, "Wheel")
	var distant := _mesh(assembly, "Distant")
	var parts := assembly.find_child("Parts", true, false)
	if body == null or wheel == null or distant == null:
		assembly.free()
		push_error("Missing vehicle mesh in " + String(spec.id))
		return {}
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://scripts/vehicles/enamel.gdshader")
	var base := (spec.paint as Color).srgb_to_linear()
	enamel.set_shader_parameter("parked_paint", Vector3(base.r, base.g, base.b))
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scripts/vehicles/cabin_glass.gdshader")
	if spec.get("exposed_windscreen", false):
		glass.shader = preload("res://scripts/vehicles/open_windscreen.gdshader")
	else:
		glass.set_shader_parameter("traffic_distance", spec.length * TRAFFIC_DETAIL_LENGTHS)
	glass.set_shader_parameter("roof_height", spec.height)
	# Retain the imported index buffers and the generated mesh LODs.
	_finish(body, enamel, _trim, glass)
	# All cars of this model share one wheel material. The distant mesh
	# keeps its single surface and never pays for a tread pattern.
	var tyre := ShaderMaterial.new()
	tyre.shader = preload("res://scripts/vehicles/tyre.gdshader")
	tyre.set_shader_parameter("tyre_size", Vector2(spec.tire * .5, spec.radius))
	wheel.surface_set_material(0, tyre)
	distant.surface_set_material(0, _trim)
	var positions := PackedVector3Array()
	var bounds := body.get_aabb().merge(distant.get_aabb())
	var model := spec.duplicate()
	if parts:
		var trim := ShaderMaterial.new()
		trim.shader = preload("res://scripts/vehicles/cabin_trim.gdshader")
		model["parts"] = {}
		for part: MeshInstance3D in parts.get_children():
			_finish(part.mesh, enamel, trim, glass)
			model.parts[part.name] = part.mesh
			bounds = bounds.merge(part.transform * part.get_aabb())
	assembly.free()
	var axles: Vector2 = spec.axles
	for z: float in [axles.x, axles.y]:
		for side: int in [-1, 1]:
			var mount := Vector3(side * float(spec.track) * 0.5, spec.radius, z)
			positions.append(mount)
			bounds = bounds.merge(Transform3D(Basis.IDENTITY, mount) * wheel.get_aabb())
	model.merge({"scene": scene, "body": body, "wheel": wheel, "distant": distant,
		"wheel_positions": positions, "local_bounds": bounds.grow(.05)})
	return model


static func _finish(mesh: ArrayMesh, enamel: Material, trim: Material, glass: Material) -> void:
	for i in mesh.get_surface_count():
		match mesh.surface_get_material(i).resource_name:
			"Paint":
				mesh.surface_set_material(i, enamel)
			"Trim":
				mesh.surface_set_material(i, trim)
			"Glass":
				mesh.surface_set_material(i, glass)


static func _mesh(scene: Node, title: String) -> ArrayMesh:
	var part := scene.find_child(title, true, false) as MeshInstance3D
	return part.mesh as ArrayMesh if part else null


static func instantiate_model(parent: Node3D, model: Dictionary) -> void:
	if model.has("parts"):
		# Preserve the hinges, interior lights and anchors of a furnished vehicle.
		var coach := (model.scene as PackedScene).instantiate()
		coach.find_child("LevelOfDetail", true, false).free()
		parent.add_child(coach)
		return
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = model.body
	parent.add_child(body)
	for mount: Vector3 in model.wheel_positions:
		var wheel := MeshInstance3D.new()
		wheel.mesh = model.wheel
		wheel.position = mount
		parent.add_child(wheel)

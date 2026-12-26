extends SceneTree

const Lamps := preload("res://scripts/game/interactions/vehicles/lamps.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
const Parked := preload("res://tools/city_editor/parked_vehicle.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var fleet := Fleet.new()
	var catalog := Catalog.new()
	var pose := Transform3D(Basis(Vector3.UP, .48), Vector3(30, 2, 14))
	for spec: Dictionary in Parked.VehicleCatalog.Library.MODELS:
		var model := Parked.VehicleCatalog.model(spec.id)
		var editor := catalog.instantiate_object(spec.id)
		editor.transform = pose
		root.add_child(editor)
		var live := fleet.create(spec.id, pose) as Fleet.Car
		var shapes := live.find_children("*", "CollisionShape3D", true, false)
		Parked.attach_distance(live, spec.id)
		root.add_child(live)
		_check(shapes.size() > 0 and live.find_children("*", "CollisionShape3D", true, false) == shapes
				and live.wheels.size() == 4, spec.id + " keeps the driving rig")
		_verify(editor, model)
		_verify(live, model)
		_check(live.get_node("Distant").mesh == editor.find_child("Distant", true, false).mesh,
				spec.id + " shares the authored distance mesh between modes")
		if spec.id in ["juniper", "mesa_suntrail"]:
			_switches(live, fleet)
		live.free()
		editor.free()
	print("PARKED_LOD_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _verify(car: Node3D, model: Dictionary) -> void:
	var far := car.find_child("Distant", true, false) as MeshInstance3D
	_check(far and far.mesh == model.distant and far.global_transform.is_equal_approx(car.global_transform)
			and far.visible and far.visibility_parent.is_empty(), model.id + " matches the road origin")
	if not far:
		return
	_check(far.visibility_range_begin - far.visibility_range_begin_margin > 50.0
			and far.visibility_range_end == 0.0,
			model.id + " clear of the driving camera and visible across the island")
	var wheels := 0
	var bodies := 0
	for part: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if part == far:
			continue
		_check(part.get_node_or_null(part.visibility_parent) == far, model.id + " switches " + String(part.name))
		if part.mesh == model.wheel:
			wheels += 1
		if part.mesh == model.body:
			bodies += 1
	_check(wheels == 4 and bodies == 1, model.id + " one near car")


func _switches(car: Fleet.Car, fleet: Fleet) -> void:
	var id := String(car.get_meta(&"model_id"))
	var twin := fleet.create(id, car.transform.translated(Vector3.RIGHT * 18.0)) as Fleet.Car
	Parked.attach_distance(twin, id)
	root.add_child(twin)
	var far := car.get_node(^"Distant") as MeshInstance3D
	var other := twin.get_node(^"Distant") as MeshInstance3D
	var shared := far.get_active_material(0) as ShaderMaterial
	var rig := car._rig
	var state := Lamps.Switches.new(car)
	state.mode = Lamps.ON
	state.hazards = true
	state.tick(0.0, true)
	var lit := far.get_active_material(0) as ShaderMaterial
	_check(lit != shared and lit.shader == shared.shader and lit.get_shader_parameter("manual_lamps") == Lamps.ON
			and other.get_active_material(0) == shared and not other.get_surface_override_material(0),
			id + " switches a single distance model and retains its paint and glass shader")
	var lens: Variant = lit.get_shader_parameter("flash_lenses")
	_check(lens is Vector4 and lens != Vector4.ZERO and (id != "juniper" or (lens.z == 7 and lens.w == 8)),
			id + " flashes the lenses present on the proxy")
	state.tick(.4)
	_check(far.get_active_material(0) == lit and lit.get_shader_parameter("flash_lenses") == Vector4.ZERO
			and lit.get_shader_parameter("manual_lamps") == Lamps.ON, id + " retains the beam between pulses")
	car.set_driver(true)
	car.set_first_person(true)
	state.tick(.4)
	_check(rig._body.get_active_material(rig._trim) == rig._moving and far.get_active_material(0) == lit
			and lit.get_shader_parameter("flash_lenses") == lens, id + " keeps both levels in sync while driving")
	car.set_driver(false)
	state.tick(0.0)
	state.mode = Lamps.AUTO
	state.hazards = false
	_check(not state.tick(0.0, true) and far.get_active_material(0) == shared and not far.get_surface_override_material(0)
			and not rig._body.get_surface_override_material(rig._trim) and other.get_active_material(0) == shared,
			id + " restores both shared materials on auto")
	for i in rig._body.mesh.get_surface_count():
		_check(rig._body.get_active_material(i) == twin._rig._body.get_active_material(i),
				id + " leaves near paint, trim and cockpit glass unchanged")
	twin.free()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

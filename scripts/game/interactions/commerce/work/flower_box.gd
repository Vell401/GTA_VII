extends Node3D

## Reuse the Solstice carton without its rolled posters or printed sleeves.
## These are the wrapped flowers from the Bayglass cart, distinct from
## the one personal bouquet in the player's bag. No new collision surfaces.
const Posters := preload("res://assets/streetscape/solstice_posters.glb")
const Bouquet := preload("res://scripts/game/interactions/neighbours/bouquet.gd")
const BEDS := {
	"breakwater_pickup": Vector3(0, .706, 1.98),
	"tideline": Vector3(0, 1.026, 2.37),
	"lowtide": Vector3(0, .478, 1.65),
	"harbor_van": Vector3(0, .54, 2.25),
}
static var _carton: ArrayMesh


static func _liner(p: Vector3) -> bool:
	if p.y > .355 or (p.y > .03 and p.y < .317 and absf(p.z) > .1804):
		return false
	if absf(p.x) > .2545 and p.y < .19:
		return false
	return absf(p.x) >= .241 or absf(p.z) >= .167


static func _prepare() -> void:
	if _carton:
		return
	Bouquet.prepare()
	_carton = ArrayMesh.new()
	var scene := Posters.instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for j in range(0, indices.size(), 3):
				if _liner(vertices[indices[j]]) and _liner(vertices[indices[j + 1]]) and _liner(vertices[indices[j + 2]]):
					keep.append(indices[j])
					keep.append(indices[j + 1])
					keep.append(indices[j + 2])
			if not keep.is_empty():
				source[Mesh.ARRAY_INDEX] = keep
				_carton.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source)
				_carton.surface_set_material(_carton.get_surface_count() - 1, part.mesh.surface_get_material(i))
	scene.free()


func mount(car: RigidBody3D, number: int) -> void:
	name = "BayglassDelivery"
	var model: String = car.get_meta(&"model_id")
	if model == "mesa_suntrail":
		# Rear bunk, clear of the aisle, the pillows and the cupboard door.
		var bed := car.find_child("Bed", true, false) as Node3D
		position = car.to_local(bed.global_position) + Vector3(.10, .016, -.25)
	elif BEDS.has(model):
		position = BEDS[model]
	else:
		# Closed boots carry the receipt, without rendering through the lid.
		return
	pack_flowers(number)


func pack_flowers(number: int) -> void:
	_prepare()
	var carton := MeshInstance3D.new()
	carton.mesh = _carton
	add_child(carton)
	for slot in [-1, 0, 1]:
		var flowers := MeshInstance3D.new()
		flowers.mesh = Bouquet._flowers
		flowers.custom_aabb = Bouquet.CROP
		var grip := Vector3(slot * .15, .235 if slot == 0 else .19, -.060 if slot == 0 else .045)
		var twist := Basis(Vector3.UP, 1.9 * slot)
		var tilt := Basis(Vector3.FORWARD, slot * .19) * twist.scaled(Vector3.ONE * .80)
		flowers.transform = Transform3D(tilt, grip - tilt * Bouquet.GRIP)
		add_child(flowers)
	for side in [-1, 1]:
		var label := Label3D.new()
		label.text = "BAYGLASS\n№ %d" % number
		label.rotation.y = PI if side < 0 else 0
		label.position = Vector3(0, .172, side * .184)
		label.pixel_size = .00088
		label.font_size = 70
		label.modulate = Color("#183d46")
		label.double_sided = false
		label.outline_size = 0
		add_child(label)

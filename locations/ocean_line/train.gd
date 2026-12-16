extends Node3D

var _doors: Array[Node3D] = []
var _cars: Array[MeshInstance3D] = []
var _head: MeshInstance3D
var _tail: MeshInstance3D
var _outbound: StandardMaterial3D
var _inbound: StandardMaterial3D
var _white := _lens(Color("#e1fbff"), 2.25)
var _red := _lens(Color("#ff293b"), 1.8)


## Keep the detailed cab and saloon in the catalogue at any zoom.
func prepare_preview() -> void:
	$Artwork/OceanLine714/Horizon.free()


func _ready() -> void:
	var train := $Artwork/OceanLine714
	var horizon := train.get_node_or_null("Horizon") as MeshInstance3D
	for part: MeshInstance3D in train.get_children():
		var data: Dictionary = part.get_meta(&"extras", {})
		if data.has("slide"):
			# The carrier tracks each leaf directly in train coordinates.
			part.reparent(self, false)
			part.set_meta(&"closed_z", part.position.z)
			part.set_meta(&"slide", data.slide)
			_doors.append(part)
		elif part.name.ends_with("Shell") or part == horizon:
			var panel := (part.mesh as ArrayMesh).surface_find_by_name("Destination")
			part.set_meta(&"panel", panel)
			_cars.append(part)
			if not _outbound:
				_outbound = part.mesh.surface_get_material(panel)
				_inbound = _outbound.duplicate()
				_inbound.uv1_offset.y = .5
		if horizon and part != horizon and not part.name.ends_with("Lights"):
			part.visibility_parent = part.get_path_to(horizon)
	_head = train.get_node("LeadLights")
	_tail = train.get_node("RearLights")
	set_reverse(false)


func set_doors(open_fraction: float, platform_side := 1) -> void:
	for door in _doors:
		var side := signf(door.position.x)
		var t := clampf(open_fraction, 0., 1.) if side == signf(platform_side) else 0.
		door.position.x = side * (1.418 + .008 * smoothstep(0., .14, t))
		door.position.z = float(door.get_meta(&"closed_z")) + float(door.get_meta(&"slide")) * t


func set_reverse(value: bool) -> void:
	if not _head:
		return
	_head.material_override = _red if value else _white
	_tail.material_override = _white if value else _red
	for car in _cars:
		car.set_surface_override_material(car.get_meta(&"panel"), _inbound if value else _outbound)


static func _lens(color: Color, energy: float) -> StandardMaterial3D:
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = color
	lamp.roughness = .17
	lamp.emission_enabled = true
	lamp.emission = color
	lamp.emission_energy_multiplier = energy
	return lamp

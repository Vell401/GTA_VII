extends RefCounted

## City survey grade is measured at the asphalt edge, the same datum as a workshop port.
const EDGE_LEVEL := .144
const CROWN := .055
const PHYSICS_LAYER := 2
const WALK_RISE := .15
const WALK_LEVEL := EDGE_LEVEL + WALK_RISE
const MEDIAN_RISE := .27
const Parts := preload("res://scripts/roads/road_parts.gd")
const CURB := "Pale precast edge"
const SIDEWALK := "Broom finished pedestrian concrete"

static var _finishes := {}


static func crossing_at(crossings: Array, junction: Vector2, direction: Vector2) -> Dictionary:
	for crossing: Dictionary in crossings:
		if junction.distance_squared_to(crossing.center) < .04 and direction.dot(crossing.outward) > .98:
			return crossing
	return {}


static func material(surface_name: String) -> Material:
	if _finishes.is_empty():
		var scene := load(Parts.PARTS.avenue_straight_32.path) as PackedScene
		var section := scene.instantiate() as Node3D
		var meshes := section.find_children("*", "MeshInstance3D", true, false)
		if section is MeshInstance3D:
			meshes.append(section)
		for mesh: MeshInstance3D in meshes:
			for i in mesh.mesh.get_surface_count():
				var finish := mesh.get_active_material(i)
				if finish != null:
					_finishes[finish.resource_name] = finish
		section.free()
	return _finishes[surface_name]

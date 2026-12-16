extends RefCounted

## Temporary overrides in the isolated benchmark process. Keep transforms
## and collision geometry intact, including in the hidden-building tests.
const Session := preload("res://scripts/game/session.gd")
const DEFAULT := ["base", "hide-towers", "tower-shadows-off", "tower-lod", "tower-opaque",
		"tower-plain", "hide-props", "hide-airfield-buildings", "paving-plain",
		"hide-water", "hide-jet", "post-off", "shadows-off", "base"]

var game: Session
var towers: Array[MeshInstance3D] = []
var other: Array[MeshInstance3D] = []
var models: Dictionary = {}
var undo: Array[Callable] = []


func _init(session: Session) -> void:
	game = session
	for node: Node3D in session.ports.get_children():
		var path := node.scene_file_path
		if not path.begins_with("res://assets/architecture/"):
			continue
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			meshes.append(node)
		if node.position.x >= 210.0:
			towers.append_array(meshes)
			var id := path.get_file().get_basename()
			if not models.has(id):
				models[id] = []
			models[id].append_array(meshes)
		else:
			other.append_array(meshes)


func reset() -> void:
	for restore in undo:
		restore.call()
	undo.clear()


func _set_value(target: Object, property: StringName, value: Variant) -> void:
	undo.append(target.set.bind(property, target.get(property)))
	target.set(property, value)


func apply(label: String) -> int:
	reset()
	var plain := StandardMaterial3D.new()
	match label:
		"base":
			return 0
		"hide-towers":
			for mesh in towers:
				_set_value(mesh, &"visible", false)
		"tower-shadows-off":
			for mesh in towers:
				_set_value(mesh, &"cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		"tower-lod":
			for mesh in towers:
				_set_value(mesh, &"lod_bias", 0.1)
		"tower-plain":
			for mesh in towers:
				_set_value(mesh, &"material_override", plain)
		"tower-opaque":
			for mesh in towers:
				for i in mesh.mesh.get_surface_count():
					var mat := mesh.get_active_material(i) as BaseMaterial3D
					if not mat or mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
						continue
					var copy := mat.duplicate() as BaseMaterial3D
					copy.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					undo.append(mesh.set_surface_override_material.bind(i, mesh.get_surface_override_material(i)))
					mesh.set_surface_override_material(i, copy)
		"hide-props":
			for mesh in game.ports.find_children("*", "MultiMeshInstance3D", true, false):
				_set_value(mesh, &"visible", false)
		"hide-airfield-buildings":
			for mesh in other:
				_set_value(mesh, &"visible", false)
		"hide-water":
			_set_value(game.ports.get_node("JuniperBay"), &"visible", false)
		"hide-jet":
			_set_value(game.player.vehicle, &"visible", false)
		"paving-plain":
			for mesh in game.ports.get_children():
				if mesh is MeshInstance3D and mesh.mesh is BoxMesh and mesh.mesh.material is ShaderMaterial:
					_set_value(mesh, &"material_override", plain)
		"post-off":
			var env := game.lighting._environment
			_set_value(env, &"ssao_enabled", false)
			_set_value(env, &"ssil_enabled", false)
			_set_value(game.get_viewport(), &"use_taa", false)
		"ssao-off":
			_set_value(game.lighting._environment, &"ssao_enabled", false)
		"ssil-off":
			_set_value(game.lighting._environment, &"ssil_enabled", false)
		"taa-off":
			_set_value(game.get_viewport(), &"use_taa", false)
		"msaa-off":
			_set_value(game.get_viewport(), &"msaa_3d", Viewport.MSAA_DISABLED)
		"shadows-off":
			_set_value(game.lighting._sun, &"shadow_enabled", false)
		"hard-sun":
			_set_value(game.lighting._sun, &"light_angular_distance", 0.0)
		_:
			if not models.has(label):
				return -1
			for mesh in models[label]:
				_set_value(mesh, &"visible", false)
	return undo.size()

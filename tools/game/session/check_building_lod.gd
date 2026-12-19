extends SceneTree

const Lod := preload("res://scripts/game/session/building_lod.gd")
const Bookshop := preload("res://assets/architecture/paper_nautilus.glb")
const Courtyard := preload("res://assets/architecture/corte_mirto.glb")
const Lamp := preload("res://assets/streetscape/marina_streetlamp.glb")
const Grate := preload("res://assets/streetscape/paloma_tree_grate.glb")

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	var lod := Lod.new(true)
	_building(lod, Bookshop)
	_building(lod, Courtyard)
	_street_furniture(lod)
	_fallbacks(lod)
	print("BUILDING_LOD_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _original(model: Node) -> MeshInstance3D:
	return model.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D


func _building(lod: Lod, scene: PackedScene) -> void:
	var instance := scene.instantiate() as Node3D
	var original := _original(instance)
	var source := original.mesh
	var collision := original.get_node("Structure")
	var editor := scene.instantiate()
	lod.attach(instance)
	var street := instance.find_child("StreetBuilding", true, false) as MeshInstance3D
	var distant := instance.find_child("DistantBuilding", true, false) as MeshInstance3D
	var caster := instance.find_child("NearShadows", true, false) as MeshInstance3D
	_check(street and distant and caster, "All gameplay levels for " + scene.resource_path)
	if street and distant and caster:
		_check(original.mesh == source and original.get_node("Structure") == collision
				and street.get_child_count() == 0 and distant.get_child_count() == 0 and caster.get_child_count() == 0,
				"Only the original building supplies collision")
		_check(not source.resource_path.is_empty() and street.mesh.resource_path.is_empty()
				and distant.mesh.resource_path.is_empty() and caster.mesh.resource_path.is_empty(),
				"Only one GLB feeds the occupied window pass")
		_check(original.get_node_or_null(original.visibility_parent) == street
				and street.get_node_or_null(street.visibility_parent) == distant
				and street.visibility_range_begin - street.visibility_range_begin_margin >= 50.0
				and street.visibility_range_begin < distant.visibility_range_begin
				and distant.visibility_range_end == 0.0, "Continuous near, street and skyline ranges")
		_check(street.transform == original.transform and distant.transform == original.transform
				and street.mesh.custom_aabb == source.get_aabb() and distant.mesh.custom_aabb == source.get_aabb()
				and street.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				and distant.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
				"Original bounds, transforms and shadow casting at both distances")
		_check(original.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and caster.get_node_or_null(caster.visibility_parent) == street and caster.transform == original.transform
				and caster.mesh.custom_aabb == source.get_aabb(), "Exactly one near shadow caster on the same range")
		_check(street.mesh.get_surface_count() < source.get_surface_count() / 2
				and distant.mesh.get_surface_count() <= 3, "Merge solid finishes into a shared draw")
		var masks := 0
		var signs := 0
		var opaque_indices := 0
		for i in source.get_surface_count():
			var mat := source.surface_get_material(i) as BaseMaterial3D
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				var sides := 2 if mat.cull_mode == BaseMaterial3D.CULL_DISABLED else 1
				opaque_indices += source.surface_get_array_index_len(i) * sides
				continue
			_check(_retained(street.mesh, source, i) and _retained(caster.mesh, source, i),
					"Keep transparent material and UVs for " + mat.resource_name)
			if mat.resource_name.begins_with("Sign "):
				signs += 1
			elif mat.albedo_texture:
				masks += 1
				_check(_retained(distant.mesh, source, i), "Keep the foliage mask in the skyline")
		_check(signs > 0 and (scene != Courtyard or masks > 0), "Exercise sign and leaf cutouts")
		var shadow := caster.mesh as ArrayMesh
		_check(shadow.surface_get_array_index_len(shadow.get_surface_count() - 1) == opaque_indices,
				"Near shadows use the complete source geometry, including the back of each awning")
		_check(_original(editor).mesh == source and _original(editor).visibility_parent.is_empty()
				and editor.find_children("*", "MeshInstance3D", true, false).size() == 1,
				"Leave the editable placement unchanged")
		var repeated := scene.instantiate()
		repeated.scale *= 1.5
		lod.attach(repeated)
		var copy := repeated.find_child("StreetBuilding", true, false) as MeshInstance3D
		_check(copy and copy.mesh == street.mesh and is_equal_approx(copy.visibility_range_begin,
				street.visibility_range_begin * 1.5), "Share geometry and scale visibility by placement")
		repeated.free()
	instance.free()
	editor.free()


func _retained(mesh: Mesh, source: Mesh, index: int) -> bool:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == source.surface_get_material(index):
			var before := source.surface_get_arrays(index)
			var after := mesh.surface_get_arrays(i)
			return before[Mesh.ARRAY_TEX_UV] == after[Mesh.ARRAY_TEX_UV] and before[Mesh.ARRAY_INDEX] == after[Mesh.ARRAY_INDEX]
	return false


func _street_furniture(lod: Lod) -> void:
	var lamp := Lamp.instantiate()
	var original := _original(lamp)
	var source := original.mesh
	lod.attach_prop(lamp)
	var far := lamp.find_child("DistantProp", true, false) as MeshInstance3D
	_check(far and original.get_node_or_null(original.visibility_parent) == far and original.mesh == source
			and far.mesh.get_surface_count() == 1 and far.visibility_range_end > 0.0, "One distant lamp draw")
	if far:
		_check(far.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES != 0,
				"Compress distant material channels")
		var arrays := far.mesh.surface_get_arrays(0)
		var glow := false
		for emission: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
			if emission.x > 0.0:
				glow = true
				break
		var finish := source.surface_get_material(0) as BaseMaterial3D
		_check(glow and absf(arrays[Mesh.ARRAY_COLOR][0].a - finish.roughness) <= 1.0 / 255.0,
				"Retain emission and surface finish on the opaque batch")
		var surfaces: Array = far.mesh.get("_surfaces")
		var levels: Array = surfaces[0].get("lods", [])
		_check(levels.size() == 2 and levels[0] > 0.0 and levels[1].size() < surfaces[0].index_data.size(),
				"Shed fine hardware using native index LODs")
	lamp.free()
	var grate := Grate.instantiate()
	var near := _original(grate)
	near.visibility_range_end = 122.0
	near.visibility_range_end_margin = 12.0
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lod.attach_prop(grate)
	far = grate.find_child("DistantProp", true, false)
	_check(far and far.visibility_range_end == near.visibility_range_end
			and far.visibility_range_end_margin == near.visibility_range_end_margin,
			"Retain the existing culling range of small props")
	_check(far and far.cast_shadow == near.cast_shadow and not grate.find_child("NearShadows", true, false),
			"Respect placements with shadows switched off")
	grate.free()


func _fallbacks(lod: Lod) -> void:
	var special := Bookshop.instantiate()
	var mesh := _original(special)
	mesh.set_surface_override_material(0, mesh.mesh.surface_get_material(1))
	lod.attach(special)
	_check(mesh.visibility_parent.is_empty(), "Respect per-instance material overrides")
	special.free()
	var port := Bookshop.instantiate()
	Lod.new().attach(port)
	var distant := port.find_child("DistantBuilding", true, false)
	_check(distant and _original(port).get_node_or_null(_original(port).visibility_parent) == distant
			and port.find_children("*", "MeshInstance3D", true, false).size() == 2
			and _original(port).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			"Keep the two-level chain in small plans and transit districts")
	port.free()

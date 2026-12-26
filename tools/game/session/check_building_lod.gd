extends SceneTree

const Lod := preload("res://scripts/game/session/building_lod.gd")
const Geometry := preload("res://scripts/game/session/district_geometry.gd")
const WINDOWS := "res://scripts/world/window_lighting.gd"
const Bookshop := preload("res://assets/architecture/paper_nautilus.glb")
const Courtyard := preload("res://assets/architecture/corte_mirto.glb")
const Cinema := preload("res://assets/architecture/solstice_cinema.glb")
const Lamp := preload("res://assets/streetscape/marina_streetlamp.glb")
const Grate := preload("res://assets/streetscape/paloma_tree_grate.glb")

var checks := 0
var errors: Array[String] = []


class Lighting extends Node3D:
	var evening := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lod := Lod.new(true)
	_building(lod, Bookshop)
	_building(lod, Courtyard)
	_building(lod, Cinema)
	_grain_silos(lod)
	_backed_details()
	_late_lighting(lod)
	if ResourceLoader.exists(WINDOWS):
		_windows(lod)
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
			_check(_retained(caster.mesh, source, i), "Keep near shadow UVs for " + mat.resource_name)
			if mat.resource_name.begins_with("Sign "):
				signs += 1
				_check(_lettering(street.mesh, source, i), "Keep lettering, UVs and paint for " + mat.resource_name)
			else:
				_check(_retained(street.mesh, source, i), "Keep transparent material for " + mat.resource_name)
				if mat.albedo_texture:
					masks += 1
					_check(_retained(distant.mesh, source, i), "Keep the foliage mask in the skyline")
		_check(_batches(street.mesh) == ceili(float(signs) / Lod.SIGN_SLOTS)
				and _batches(distant.mesh) == 0 and _batches(source) == 0,
				"Only the intermediate level groups lettering")
		_check(scene != Cinema or signs > Lod.SIGN_SLOTS, "Exercise the second set of sign textures")
		_check(signs > 0 and (scene != Courtyard or masks > 0), "Exercise sign and leaf cutouts")
		var shadow := caster.mesh as ArrayMesh
		_check(shadow.surface_get_array_index_len(shadow.get_surface_count() - 1) == opaque_indices,
				"Near shadows use the complete source geometry, including the back of each awning")
		_shadow_geometry(source, shadow, street.mesh)
		_skyline_geometry(distant.mesh)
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


func _late_lighting(lod: Lod) -> void:
	# A small editor plan can already have illuminated stock and an
	# occupied-window pass when it crosses the large-plan threshold.
	var model := Bookshop.instantiate() as Node3D
	var part := _original(model)
	var source := part.mesh as ArrayMesh
	var pane := -1
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as StandardMaterial3D
		if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.albedo_texture:
			pane = i
			break
	_check(pane >= 0, "Bookshop has a transparent display")
	if pane < 0:
		model.free()
		return
	var finish := source.surface_get_material(pane).duplicate() as Material
	part.set_surface_override_material(pane, finish)
	part.set_meta(&"_window_finishes", {pane: finish})
	var rooms := MeshInstance3D.new()
	rooms.mesh = source
	rooms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rooms.set_meta(&"_window_light_pass", true)
	model.add_child(rooms)
	var geometry := Geometry.new()
	geometry._walls(model)
	lod.attach(model)
	var walls := model.find_children("*", "OccluderInstance3D", true, false)
	var expected := Geometry._opaque_faces(source)
	_check(walls.size() == 1 and walls[0].occluder.get_vertices() == expected.get_vertices(),
			"Keep only the authored opaque walls around the display")
	_check(model.find_child("DistantBuilding", true, false) and part.get_surface_override_material(pane) == finish
			and rooms.visible and rooms.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"Keep both facade detail levels and the existing illuminated window pass")
	var custom := Bookshop.instantiate() as Node3D
	var changed := _original(custom)
	changed.set_meta(&"_window_finishes", {pane: finish})
	var replacement := finish.duplicate() as Material
	changed.set_surface_override_material(pane, replacement)
	geometry._walls(custom)
	lod.attach(custom)
	_check(changed.visibility_parent.is_empty() and custom.find_children("*", "OccluderInstance3D", true, false).is_empty(),
			"Respect user replacements of a managed shop finish")
	custom.free()
	geometry.free()
	model.free()


func _grain_silos(lod: Lod) -> void:
	# The six silos have curved walls made of narrow concrete strips.
	# Each opaque skyline level must still block the view through every bin.
	var model := preload("res://assets/architecture/gaviota_grain.glb").instantiate()
	lod.attach(model)
	var distant := model.find_child("DistantBuilding", true, false) as MeshInstance3D
	_check(distant != null, "Grain terminal has a skyline mesh")
	if distant:
		var mesh := distant.mesh as ArrayMesh
		var opaque := false
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as ShaderMaterial
			if not material or material.shader != Lod.FACADE:
				continue
			opaque = true
			var arrays := mesh.surface_get_arrays(i)
			var points: PackedVector3Array = distant.transform * arrays[Mesh.ARRAY_VERTEX]
			var stride := RenderingServer.mesh_surface_get_format_index_stride(mesh.surface_get_format(i), points.size())
			var levels: Array = mesh.get("_surfaces")[i].get("lods", [])
			for level in range(-2, levels.size(), 2):
				var error := 0.0 if level < 0 else float(levels[level])
				var indices := Lod.Batch._lod(arrays, levels, stride, error)
				for k in 6:
					var from := Vector3(-7.21 + 4.43 * k + .17, 8.6, 12.0)
					var hit := false
					for j in range(0, indices.size(), 3):
						var point: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.FORWARD,
								points[indices[j]], points[indices[j + 1]], points[indices[j + 2]])
						if point != null and point.z > 3.2 and point.z < 3.5:
							hit = true
							break
					_check(hit, "Solid grain silo %d at skyline error %.2f" % [k, error])
		_check(opaque, "Grain terminal keeps its opaque walls")
	model.free()


# A repeated wall panel and two thin accents per bay. The smaller parts
# together exceed the loss budget. Only the inset accent has a backing.
func _backed_details() -> void:
	var batch := Lod.Batch.new()
	var expected := PackedInt32Array()
	for i in 10:
		for j in 3:
			var start := batch.points.size()
			var origin := Vector3(i * 2.0, 0, 0)
			var side := 1.0 if j == 0 else .5
			if j:
				origin += Vector3(.25 if j == 1 else 1.25, .25, .1)
			# Similar projections can be separated by a room or face away
			# from each other. Neither is safe backing on a diagonal view.
			if i == 1 and j == 1:
				origin.z = 3.0
			for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3(1, 1, 0)]:
				batch.points.append(origin + offset * side)
				batch.uv.append(Vector2.ONE if i == 0 and j == 1 else Vector2.ZERO)
				batch.uv2.append(Vector2.ZERO)
			var reversed := i == 2 and j == 1
			for corner in [2, 1, 0, 2, 3, 1] if reversed else [0, 1, 2, 1, 3, 2]:
				batch.indices.append(start + corner)
				if j != 1 or i < 3:
					expected.append(start + corner)
	var levels := {}
	batch._skyline(levels)
	_check(levels.get(1.50) == expected, "Only omit unlit details backed by a nearby panel facing the same way")
	var model := preload("res://assets/architecture/loma_block_house.glb").instantiate()
	Lod.new(true).attach(model)
	var distant := model.find_child("DistantBuilding", true, false) as MeshInstance3D
	_check(distant != null, "Build the Loma skyline")
	if distant:
		_skyline_geometry(distant.mesh)
	model.free()


func _skyline_geometry(mesh: ArrayMesh) -> void:
	var levels := 0
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as ShaderMaterial
		if not mat or mat.shader != Lod.FACADE:
			continue
		var geometry := mesh.surface_get_arrays(i)
		var indices: PackedInt32Array = geometry[Mesh.ARRAY_INDEX]
		var points: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
		var stride := RenderingServer.mesh_surface_get_format_index_stride(mesh.surface_get_format(i), points.size())
		var data: Array = mesh.get("_surfaces")[i].get("lods", [])
		var previous := indices
		for j in range(0, data.size(), 2):
			var coarse := Lod.Batch._lod(geometry, data, stride, data[j])
			_check(coarse.size() > 0 and coarse.size() % 3 == 0 and coarse.size() < previous.size(),
					"Each skyline level removes work without losing the whole building")
			var cursor := 0
			var missing := 0
			var lights := 0
			for k in range(0, previous.size(), 3):
				if cursor < coarse.size() and coarse[cursor] == previous[k] and coarse[cursor + 1] == previous[k + 1] \
						and coarse[cursor + 2] == previous[k + 2]:
					cursor += 3
					continue
				var point := previous[k]
				if geometry[Mesh.ARRAY_TEX_UV][point] != Vector2.ZERO or geometry[Mesh.ARRAY_TEX_UV2][point].x != 0.0:
					lights += 1
				var a := points[point]
				var b := points[previous[k + 1]]
				var c := points[previous[k + 2]]
				var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
				if (b - a).cross(c - a).length() > 1.30 or longest > 9.1:
					missing += 1
			_check(cursor == coarse.size() and missing == 0, "Original winding, broad faces and long cornices")
			_check(lights == 0, "Keep emissive details in every skyline level")
			previous = coarse
			levels += 1
	_check(levels >= 2, "Additional screen-space detail levels for the skyline")


func _shadow_geometry(source: ArrayMesh, shadow: ArrayMesh, street: ArrayMesh) -> void:
	var expected := PackedVector3Array()
	var vertices := 0
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var arrays := source.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		vertices += points.size()
		var faces := PackedVector3Array()
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			faces.append(points[index])
		expected.append_array(faces)
		if mat.cull_mode == BaseMaterial3D.CULL_DISABLED:
			faces.reverse()
			expected.append_array(faces)
	var last := shadow.get_surface_count() - 1
	var opaque := shadow.surface_get_arrays(last)
	var actual := PackedVector3Array()
	var compact: PackedVector3Array = opaque[Mesh.ARRAY_VERTEX]
	for index: int in opaque[Mesh.ARRAY_INDEX]:
		actual.append(compact[index])
	_check(actual == expected and compact.size() < vertices,
			"Share shadow vertices without moving or reversing any close triangle")
	var surface: Dictionary = shadow.get("_surfaces")[last]
	var levels: Array = surface.get("lods", [])
	var count := street.surface_get_array_index_len(street.get_surface_count() - 1)
	var stride := RenderingServer.mesh_surface_get_format_index_stride(shadow.surface_get_format(last), compact.size())
	_check(levels.size() == 2 and levels[0] > 0.0 and levels[1].size() == count * stride
			and count < expected.size(), "Use the street triangles for smaller shadows")


func _retained(mesh: Mesh, source: Mesh, index: int) -> bool:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == source.surface_get_material(index):
			var before := source.surface_get_arrays(index)
			var after := mesh.surface_get_arrays(i)
			return before[Mesh.ARRAY_TEX_UV] == after[Mesh.ARRAY_TEX_UV] and before[Mesh.ARRAY_INDEX] == after[Mesh.ARRAY_INDEX]
	return false


func _batches(mesh: Mesh) -> int:
	var count := 0
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as ShaderMaterial
		if mat and mat.shader == Lod.SIGN_SHADER:
			count += 1
	return count


func _lettering(mesh: Mesh, source: Mesh, index: int) -> bool:
	var mat := source.surface_get_material(index) as StandardMaterial3D
	var src := source.surface_get_arrays(index)
	var tint := mat.albedo_color
	var glow := mat.emission
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		tint = tint.srgb_to_linear()
		glow = glow.srgb_to_linear()
	glow *= mat.emission_energy_multiplier
	for i in mesh.get_surface_count():
		var batch := mesh.surface_get_material(i) as ShaderMaterial
		if not batch or batch.shader != Lod.SIGN_SHADER:
			continue
		var arrays := mesh.surface_get_arrays(i)
		var paint: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var light: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
		var cursor := 0
		for vertex: int in arrays[Mesh.ARRAY_INDEX]:
			var fields: Vector2 = arrays[Mesh.ARRAY_TEX_UV2][vertex]
			if batch.get_shader_parameter("label%d" % int(fields.x)) != mat.albedo_texture:
				continue
			if cursor >= src[Mesh.ARRAY_INDEX].size():
				return false
			var original: int = src[Mesh.ARRAY_INDEX][cursor]
			var j := vertex * 4
			var color := Color(paint[j], paint[j + 1], paint[j + 2], paint[j + 3])
			var emission := Color(light[j], light[j + 1], light[j + 2], light[j + 3])
			if arrays[Mesh.ARRAY_VERTEX][vertex] != src[Mesh.ARRAY_VERTEX][original] \
					or arrays[Mesh.ARRAY_TEX_UV][vertex] != src[Mesh.ARRAY_TEX_UV][original] \
					or not is_equal_approx(fields.y, mat.albedo_color.a) \
					or not color.is_equal_approx(Color(tint, mat.roughness)) \
					or not emission.is_equal_approx(Color(glow, mat.metallic)):
				return false
			cursor += 1
		if cursor == src[Mesh.ARRAY_INDEX].size():
			return true
	return false


func _windows(lod: Lod) -> void:
	var host := Lighting.new()
	root.add_child(host)
	var building := Bookshop.instantiate() as Node3D
	host.add_child(building)
	lod.attach(building)
	var windows = (load(WINDOWS) as Script).new()
	if windows.has_method(&"set_sun_height"):
		windows.set_sun_height(1.0, 0.0)
	windows.display(building, host)
	_check(not building.has_node("OccupiedWindows"), "No window pass at noon")
	host.evening = true
	if windows.has_method(&"set_sun_height"):
		windows.set_sun_height(-.1, 1.0)
	windows.display(building, host)
	var lit := building.get_node_or_null("OccupiedWindows") as Node3D
	_check(lit and lit.visible and lit.get_child_count() == 1, "The original bookshop lights exactly once")
	host.evening = false
	if windows.has_method(&"set_sun_height"):
		windows.set_sun_height(1.0, 0.0)
	windows.display(building, host)
	var street := building.find_child("StreetBuilding", true, false) as MeshInstance3D
	_check(lit and not lit.visible and street and _batches(street.mesh) == 1,
			"Evening windows switch off without changing the sign batch")
	host.free()


func _street_furniture(lod: Lod) -> void:
	var lamp := Lamp.instantiate()
	var original := _original(lamp)
	var source := original.mesh
	lod.attach_prop(lamp)
	var far := lamp.find_child("DistantProp", true, false) as MeshInstance3D
	_check(far and original.get_node_or_null(original.visibility_parent) == far and original.mesh == source
			and far.mesh.get_surface_count() == 1 and far.visibility_range_end > 0.0, "One distant lamp draw")
	if far:
		var caster := lamp.find_child("NearShadows", true, false) as MeshInstance3D
		_shadow_geometry(source, caster.mesh, far.mesh)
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
	if far:
		var distant := far.mesh as ArrayMesh
		_check(distant.surface_get_array_index_len(0) < near.mesh.get_faces().size() / 2,
				"Drop the underside of the distant grate while retaining its perforated cover")
	grate.free()


func _fallbacks(lod: Lod) -> void:
	var special := Bookshop.instantiate()
	var mesh := _original(special)
	mesh.set_surface_override_material(0, mesh.mesh.surface_get_material(1))
	lod.attach(special)
	_check(mesh.visibility_parent.is_empty(), "Respect per-instance material overrides")
	special.free()
	var single := preload("res://assets/architecture/suncrest_exchange.glb").instantiate()
	lod.attach(single)
	var middle := single.find_child("StreetBuilding", true, false) as MeshInstance3D
	var shadow := single.find_child("NearShadows", true, false) as MeshInstance3D
	var source := _original(single).mesh
	var untouched := false
	for i in source.get_surface_count():
		if source.surface_get_material(i).resource_name.begins_with("Sign "):
			untouched = middle and shadow and _retained(middle.mesh, source, i) and _retained(shadow.mesh, source, i)
	_check(untouched and _batches(middle.mesh) == 0, "A single sign keeps its authored material")
	single.free()
	var altered := Bookshop.instantiate()
	var custom := _original(altered)
	custom.mesh = custom.mesh.duplicate()
	for i in custom.mesh.get_surface_count():
		var sign := custom.mesh.surface_get_material(i) as StandardMaterial3D
		if not sign.resource_name.begins_with("Sign "):
			continue
		var changed := sign.duplicate() as StandardMaterial3D
		changed.uv1_offset = Vector3(0.125, 0, 0)
		custom.mesh.surface_set_material(i, changed)
		lod.attach(altered)
		var street := altered.find_child("StreetBuilding", true, false) as MeshInstance3D
		var caster := altered.find_child("NearShadows", true, false) as MeshInstance3D
		_check(caster and _retained(caster.mesh, custom.mesh, i) and _batches(caster.mesh) == 0,
				"Keep custom UV transforms in the shadow pass")
		_check(street and _retained(street.mesh, custom.mesh, i) and _batches(street.mesh) == 1,
				"Keep a material with a custom UV transform while grouping its compatible neighbours")
		break
	altered.free()
	var port := Bookshop.instantiate()
	Lod.new().attach(port)
	var distant := port.find_child("DistantBuilding", true, false)
	_check(distant and _original(port).get_node_or_null(_original(port).visibility_parent) == distant
			and port.find_children("*", "MeshInstance3D", true, false).size() == 2
			and _original(port).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			"Keep the two-level chain in small plans and transit districts")
	port.free()

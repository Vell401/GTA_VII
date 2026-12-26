extends RefCounted

## Share derived meshes between the editor and its temporary play copy.
## The original GLB still supplies collision, signs and occupied window data.
const FACADE := preload("res://scripts/game/session/facade_lod.gdshader")
const Finishes := preload("res://scripts/buildings/facade_finishes.gd")
const SIGN_SHADER := preload("res://scripts/game/session/facade_signs.gdshader")
const SIGN_SLOTS := 8
const STREET_DISTANCE := 60.0
const DISTANT_DISTANCE := 200.0
const PROP_DISTANCE := 24.0

class Levels:
	var street: ArrayMesh
	var distant: ArrayMesh
	var shadow: ArrayMesh

var _cache: Dictionary[ArrayMesh, Levels] = {}
var _opaque := ShaderMaterial.new()
var _glass := StandardMaterial3D.new()
var _street_detail: bool
var _sign_defaults := {}


class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var coarse := PackedInt32Array()
	var shadow_indices := PackedInt32Array()
	var shadow_points := PackedVector3Array()
	var shadow_lod := PackedInt32Array()

	static func _lod(arrays: Array, levels: Array, stride: int, limit: float) -> PackedInt32Array:
		# Each imported LOD is an error in metres followed by packed indices.
		# The coarsest entries can collapse whole rows of glazing or a roof.
		var data := PackedByteArray()
		for i in range(0, levels.size(), 2):
			if float(levels[i]) > limit:
				break
			data = levels[i + 1]
		if data.is_empty():
			return arrays[Mesh.ARRAY_INDEX]
		if stride == 4:
			return data.to_int32_array()
		var local := PackedInt32Array()
		local.resize(data.size() / 2)
		for i in local.size():
			local[i] = data.decode_u16(i * 2)
		return local

	func append(arrays: Array, mat: BaseMaterial3D, levels: Array, stride: int, limit: float,
			next_limit := 0.0, wall := false) -> void:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var local := _lod(arrays, levels, stride, limit)
		var start := points.size()
		var next := PackedInt32Array()
		if next_limit > 0.0:
			next = _lod(arrays, levels, stride, next_limit)
			_add_shadow(vertices, arrays[Mesh.ARRAY_INDEX], local, mat.cull_mode == BaseMaterial3D.CULL_DISABLED)
		if next.is_empty() and local.size() < vertices.size():
			# Compact sparse LODs. A bookcase can use <5% of its original vertices.
			var remap := PackedInt32Array()
			remap.resize(vertices.size())
			remap.fill(-1)
			for index: int in local:
				if remap[index] < 0:
					remap[index] = points.size()
					points.append(vertices[index])
					normals.append(directions[index])
				indices.append(remap[index])
		else:
			points.append_array(vertices)
			normals.append_array(directions)
			for index: int in local:
				indices.append(start + index)
			for index: int in next:
				coarse.append(start + index)

		var count := points.size() - start
		var opaque := mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		if opaque and mat.cull_mode == BaseMaterial3D.CULL_DISABLED:
			# Preserve both sides of awnings and thin leaves without disabling
			# backface culling on the entire building.
			points.append_array(points.slice(start))
			normals.append_array(Transform3D(Basis.from_scale(-Vector3.ONE), Vector3.ZERO) * normals.slice(start))
			_back_faces(indices, local.size(), count)
			_back_faces(coarse, next.size(), count)
			count *= 2

		# The architecture and furniture bakers modulate paint with a grey
		# 199–255 texture. Use the mean here, keeping the original specular finish.
		var color := mat.albedo_color.darkened(0.11) if mat.albedo_texture else mat.albedo_color
		if opaque:
			color.a = mat.roughness
			var glow := mat.emission if mat.emission_enabled else Color.BLACK
			if RenderingServer.get_current_rendering_method() != "gl_compatibility":
				glow = glow.srgb_to_linear()
			glow *= mat.emission_energy_multiplier
			var params := PackedVector2Array()
			params.resize(count)
			params.fill(Vector2(glow.r, glow.g))
			uv.append_array(params)
			# Stay in the normalised UV range. A signed channel would also
			# remap the zero blue emission of all the unlit surfaces.
			params.fill(Vector2(glow.b, mat.metallic * .4 + (.6 if wall else 0.0)))
			uv2.append_array(params)
		var tint := PackedColorArray()
		tint.resize(count)
		tint.fill(color)
		colors.append_array(tint)

	static func _back_faces(buffer: PackedInt32Array, size: int, offset: int) -> void:
		var end := buffer.size()
		for i in range(end - 1, end - size - 1, -1):
			buffer.append(buffer[i] + offset)

	func _add_shadow(vertices: PackedVector3Array, full: PackedInt32Array, local: PackedInt32Array, two_sided: bool) -> void:
		# Weld identical positions within the finish before appending
		# indices. The back of an awning reuses the same positions.
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var welded := SurfaceTool.new()
		welded.create_from_arrays(arrays, Mesh.PRIMITIVE_POINTS)
		welded.index()
		arrays = welded.commit_to_arrays()
		var remap: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var start := shadow_points.size()
		shadow_points.append_array(arrays[Mesh.ARRAY_VERTEX])
		for index: int in full:
			shadow_indices.append(start + remap[index])
		for index: int in local:
			shadow_lod.append(start + remap[index])
		if two_sided:
			_back_faces(shadow_indices, full.size(), 0)
			_back_faces(shadow_lod, local.size(), 0)

	func near_shadow(transparent: Array, bounds: AABB, error: float) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if not transparent.is_empty():
			mesh.set("_surfaces", transparent)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = shadow_points
		arrays[Mesh.ARRAY_INDEX] = shadow_indices
		# The close shadow retains every triangle. As it shrinks, reuse the
		# first street index set, including both sides of awnings. Never
		# substitute the much coarser skyline mesh in a sun cascade.
		var lods := {}
		if shadow_lod.size() < shadow_indices.size():
			lods[error] = shadow_lod
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		mesh.custom_aabb = bounds
		return mesh

	# Only pairs of triangles that tile a complete rectangle can back
	# smaller details. A corner is bit 0, 1, 2 or 3 in the projection.
	func _panels(fixed: PackedInt32Array) -> Array:
		var result := [[], [], [], [], [], []]
		for i in range(0, fixed.size() - 3, 3):
			var a := points[fixed[i]]
			var b := points[fixed[i + 1]]
			var c := points[fixed[i + 2]]
			var normal := (b - a).cross(c - a)
			if normal.length_squared() < .1:
				continue
			var axis := normal.abs().max_axis_index()
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var low := a.min(b).min(c)
			var high := a.max(b).max(c)
			var masks := Vector2i.ZERO
			for j in 6:
				var p := points[fixed[i + j]]
				if p[axis] != a[axis] or (p[u] != low[u] and p[u] != high[u]) \
						or (p[v] != low[v] and p[v] != high[v]):
					masks = Vector2i.ZERO
					break
				var bit := int(p[u] == high[u]) + 2 * int(p[v] == high[v])
				masks[0 if j < 3 else 1] |= 1 << bit
			# Four distinct corners, with only opposite corners shared.
			if (masks.x | masks.y) == 15 and (masks.x & masks.y) in [6, 9]:
				var d := points[fixed[i + 3]]
				var other := (points[fixed[i + 4]] - d).cross(points[fixed[i + 5]] - d)
				if normal[axis] * other[axis] > 0.0:
					result[axis if normal[axis] > 0 else axis + 3].append(AABB(low, high - low))
		return result

	static func _covered(panels: Array, box: AABB, area: Vector3, direction: Vector3, error: float) -> bool:
		# Half the sum/difference of unsigned and signed area is the
		# coverage for each winding. Two-sided details need both faces.
		for side in 6:
			var axis := side % 3
			if (direction[axis] if side < 3 else -direction[axis]) <= -area[axis]:
				continue
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var covered := false
			for panel: AABB in panels[side]:
				# A wall across the room could leave a gap on a diagonal view.
				var at := panel.position[axis]
				if box.position[axis] < at - error or box.end[axis] > at + error:
					continue
				if panel.position[u] <= box.position[u] and panel.position[v] <= box.position[v] \
						and panel.end[u] >= box.end[u] and panel.end[v] >= box.end[v]:
					covered = true
					break
			if not covered:
				return false
		return true

	func _skyline(lods: Dictionary) -> void:
		# A silo or a curved roof can be tiled entirely with tiny triangles.
		# Stop a run only after the last reference to every vertex in it.
		# Interleaved parts stay together, so no shared edge can be split.
		var last := PackedInt32Array()
		last.resize(points.size())
		for i in indices.size():
			last[indices[i]] = i
		const ERRORS := [.44, .9, 1.50, 2.45]
		# Maximum fraction of projected surface area removed per axis.
		const MAX_LOSS := [.105, .17, .245, .32]
		var budget := PackedVector3Array()
		budget.resize(ERRORS.size())
		var fixed := PackedInt32Array()
		# Half-open index interval and the first level eligible to omit it.
		var spans: Array[Vector3i] = []
		var boxes: Array[AABB] = []
		var areas := PackedVector3Array()
		var facing := PackedVector3Array()
		var direction := Vector3.ZERO
		var total := Vector3.ZERO
		var area := Vector3.ZERO
		var start := 0
		var end := 0
		var bounds := AABB()
		for i in indices.size():
			var index := indices[i]
			bounds = AABB(points[index], Vector3.ZERO) if i == start else bounds.expand(points[index])
			end = maxi(end, last[index])
			if i % 3 != 2:
				continue
			var a := points[indices[i - 2]]
			var normal := (points[indices[i - 1]] - a).cross(points[index] - a)
			area += normal.abs()
			direction += normal
			if i < end:
				continue
			# Use projected area to distinguish a thin rail from a wall of
			# the same length. Each cross product counts twice the area.
			# Preserve lights, long cornices and every substantial panel.
			var luminous := uv[index] != Vector2.ZERO or uv2[index].x != 0.0
			var size := bounds.size.length()
			var extent := sqrt(.5 * area.length())
			var structural := luminous or area.length_squared() >= 1.6 or size >= 8.9
			var level := 0
			while level < ERRORS.size() and (size >= ERRORS[level] * 3.8 or extent >= ERRORS[level] * .46):
				level += 1
			if structural or level == ERRORS.size():
				fixed.append_array(indices.slice(start, i + 1))
			else:
				spans.append(Vector3i(start, i + 1, level))
				boxes.append(bounds)
				areas.append(area)
				facing.append(direction)
				for k in range(level, ERRORS.size()):
					budget[k] += area
			total += area
			area = Vector3.ZERO
			direction = Vector3.ZERO
			start = i + 1
		# A facade with many small panels may exceed the area budget.
		# Try only fully backed details from that level on. Keep the
		# original thresholds and every earlier removal in the same order.
		var panels := []
		var discarded := Vector3.ZERO
		var previous := indices.size()
		for k in ERRORS.size():
			var limit: Vector3 = total * MAX_LOSS[k]
			if panels.is_empty() and budget[k].min(limit) != budget[k]:
				panels = _panels(fixed)
			var first := 0
			var reduced := PackedInt32Array()
			for j in spans.size():
				var span := spans[j]
				if span.z > k:
					continue
				if span.z == k:
					if not panels.is_empty() and not _covered(panels, boxes[j], areas[j], facing[j], ERRORS[k] * .5):
						spans[j].z = ERRORS.size()
						continue
					var loss := discarded + areas[j]
					if loss.min(limit) != loss:
						spans[j].z += 1
						continue
					discarded = loss
				if first < span.x:
					reduced.append_array(indices.slice(first, span.x))
				first = span.y
			if first < indices.size():
				reduced.append_array(indices.slice(first))
			if reduced.size() < 48:
				break
			if reduced.size() < previous * .95:
				lods[ERRORS[k]] = reduced
				previous = reduced.size()

	func commit(mesh: ArrayMesh, finish: Material, error := 0.0) -> void:
		if indices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		if not uv.is_empty():
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var lods := {}
		if not coarse.is_empty() and coarse.size() < indices.size():
			lods[error] = coarse
		elif error == 0.0 and not uv.is_empty():
			_skyline(lods)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_material(mesh.get_surface_count() - 1, finish)


func _init(street_detail := false) -> void:
	_street_detail = street_detail
	_opaque.shader = FACADE
	_glass.vertex_color_use_as_albedo = true
	_glass.vertex_color_is_srgb = true
	_glass.roughness = 0.20
	_glass.metallic = 0.10
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED


func play_copy():
	# Only a matching source ArrayMesh can hit this cache. Subsequent
	# additions in the playable copy must not extend the editor's cache.
	var copy := new(_street_detail)
	copy._cache.assign(_cache)
	return copy


func release(source: ArrayMesh) -> void:
	_cache.erase(source)


func attach(building: Node3D, placement_scale := 0.0) -> void:
	_attach(building, false, placement_scale)


func attach_prop(prop: Node3D, placement_scale := 0.0) -> void:
	_attach(prop, true, placement_scale)


## An editor plan can grow beyond the large-plan threshold after the
## window pass has already run. Keep its extra draws separate from the GLB.
static func source_parts(model: Node3D) -> Array[Node]:
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	for i in range(parts.size() - 1, -1, -1):
		if parts[i].has_meta(&"_window_light_pass"):
			parts.remove_at(i)
	return parts


static func has_custom_overrides(part: MeshInstance3D) -> bool:
	# A copied or replaced finish belongs to the user. Match the exact
	# instance and surface, even if the new material looks identical.
	var managed: Dictionary = part.get_meta(&"_window_finishes", {})
	var paint: Dictionary = part.get_meta(&"_facade_paint", {}).get("surfaces", {})
	for i in part.get_surface_override_material_count():
		var material := part.get_surface_override_material(i)
		if material and material != managed.get(i) and material != paint.get(i):
			return true
	return false


func _attach(model: Node3D, prop: bool, placement_scale := 0.0) -> void:
	var parts := source_parts(model)
	if parts.size() != 1:
		return
	var original := parts[0] as MeshInstance3D
	var source := original.mesh as ArrayMesh
	if not source or source.get_surface_count() <= 3 or source.get_blend_shape_count() > 0:
		return
	if original.material_override or original.material_overlay or not original.visibility_parent.is_empty():
		return
	if not original.visible or original.visibility_range_begin > 0.0:
		return
	if has_custom_overrides(original):
		return
	var scale_factor := placement_scale if placement_scale > 0.0 else model.basis.x.length()
	attach_prepared(original, prop, scale_factor)


## Streamed copies use a single mesh already checked on the catalog sample.
## Reuse the same thresholds and shadow passes at each placement's scale.
func attach_prepared(original: MeshInstance3D, prop: bool, scale_factor: float) -> void:
	var source := original.mesh as ArrayMesh
	if not _cache.has(source):
		_cache[source] = _merge(source, prop)
	var levels := _cache[source]
	if not levels:
		return
	# Godot tests the centre of the AABB. Include the radius so the nearest
	# face keeps full detail even on a deep or uniformly scaled building.
	var radius := source.get_aabb().size.length() * 0.5
	var parent := original
	var paint: ShaderMaterial = original.get_meta(&"_facade_paint", {}).get("batch")
	if levels.street:
		var distance := PROP_DISTANCE if prop else STREET_DISTANCE
		parent = _link(parent, levels.street, "DistantProp" if prop else "StreetBuilding",
				(distance + radius) * scale_factor, (4.0 if prop else 7.0) * scale_factor)
		if paint:
			_tint_walls(parent, paint)
		if prop and radius <= 4.0 and parent.visibility_range_end == 0.0:
			parent.visibility_range_end = 480.0 * scale_factor
			parent.visibility_range_end_margin = 32.0 * scale_factor
	if levels.shadow and original.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		# Draw all opaque finishes once per cascade. Alpha masks and shop
		# windows keep their source materials and the same visibility parent.
		var caster := MeshInstance3D.new()
		caster.name = "NearShadows"
		caster.mesh = levels.shadow
		caster.layers = original.layers
		caster.transform = original.transform
		caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		original.get_parent().add_child(caster)
		caster.visibility_parent = original.visibility_parent
		original.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if levels.distant:
		var far := _link(parent, levels.distant, "DistantBuilding",
				(DISTANT_DISTANCE + radius) * scale_factor, 18.0 * scale_factor)
		if paint:
			_tint_walls(far, paint)


static func _tint_walls(part: MeshInstance3D, paint: ShaderMaterial) -> void:
	for i in part.mesh.get_surface_count():
		var material := part.mesh.surface_get_material(i) as ShaderMaterial
		if material and material.shader == FACADE:
			part.set_surface_override_material(i, paint)
			return


static func _link(near: MeshInstance3D, mesh: ArrayMesh, label: String, distance: float, margin: float) -> MeshInstance3D:
	var far := MeshInstance3D.new()
	far.name = label
	far.mesh = mesh
	far.transform = near.transform
	far.layers = near.layers
	far.cast_shadow = near.cast_shadow
	far.gi_mode = near.gi_mode
	far.visibility_range_begin = distance
	far.visibility_range_begin_margin = margin
	far.visibility_range_end = near.visibility_range_end
	far.visibility_range_end_margin = near.visibility_range_end_margin
	near.get_parent().add_child(far)
	near.visibility_parent = near.get_path_to(far)
	return far


func _can_batch_sign(mat: BaseMaterial3D, source: ArrayMesh, index: int, surface: Dictionary) -> bool:
	if not mat is StandardMaterial3D or not mat.resource_name.begins_with("Sign ") or not mat.albedo_texture:
		return false
	const REQUIRED := Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_INDEX
	if source.surface_get_format(index) & REQUIRED != REQUIRED or not surface.get("lods", []).is_empty():
		return false
	# Only batch the architectural baker's single-pass lettering. Check the
	# remaining stored settings against its template so custom masks, altered
	# UVs, extra passes and any newly enabled features keep their own material.
	if _sign_defaults.is_empty():
		var reference := StandardMaterial3D.new()
		reference.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		reference.emission_enabled = true
		for field in reference.get_property_list():
			if field.usage & PROPERTY_USAGE_STORAGE and field.name not in [
					"resource_name", "albedo_color", "albedo_texture", "emission",
					"emission_energy_multiplier", "roughness", "metallic"]:
				_sign_defaults[field.name] = reference.get(field.name)
	for key in _sign_defaults:
		if mat.get(key) != _sign_defaults[key]:
			return false
	return true


static func _add_signs(mesh: ArrayMesh, source: ArrayMesh, signs: PackedInt32Array) -> void:
	const FLAGS := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var linear := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	for first in range(0, signs.size(), SIGN_SLOTS):
		var material := ShaderMaterial.new()
		material.shader = SIGN_SHADER
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var slots := PackedVector2Array()
		var paint := PackedColorArray()
		var glow := PackedColorArray()
		var indices := PackedInt32Array()
		for slot in mini(signs.size() - first, SIGN_SLOTS):
			var index := signs[first + slot]
			var mat := source.surface_get_material(index) as StandardMaterial3D
			material.set_shader_parameter("label%d" % slot, mat.albedo_texture)
			var arrays := source.surface_get_arrays(index)
			var start := points.size()
			points.append_array(arrays[Mesh.ARRAY_VERTEX])
			normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			uv.append_array(arrays[Mesh.ARRAY_TEX_UV])
			for j: int in arrays[Mesh.ARRAY_INDEX]:
				indices.append(start + j)
			var tint := mat.albedo_color.srgb_to_linear() if linear else mat.albedo_color
			var light := mat.emission.srgb_to_linear() if linear else mat.emission
			light *= mat.emission_energy_multiplier
			for j in points.size() - start:
				slots.append(Vector2(slot, tint.a))
				paint.append(Color(tint, mat.roughness))
				glow.append(Color(light, mat.metallic))
		var batch := []
		batch.resize(Mesh.ARRAY_MAX)
		batch[Mesh.ARRAY_VERTEX] = points
		batch[Mesh.ARRAY_NORMAL] = normals
		batch[Mesh.ARRAY_TEX_UV] = uv
		batch[Mesh.ARRAY_TEX_UV2] = slots
		batch[Mesh.ARRAY_CUSTOM0] = paint.to_byte_array().to_float32_array()
		batch[Mesh.ARRAY_CUSTOM1] = glow.to_byte_array().to_float32_array()
		batch[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, batch, [], {}, FLAGS)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _merge(source: ArrayMesh, prop: bool) -> Levels:
	var surfaces = source.get("_surfaces")
	if not surfaces is Array or surfaces.size() != source.get_surface_count():
		return null
	var street := Batch.new()
	var distant := Batch.new()
	var glass := Batch.new()
	var transparent := []
	var separate := []
	var signs := PackedInt32Array()
	var masked := []
	var walls := Finishes.slots(source) if not prop else PackedInt32Array()
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if not mat or source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return null
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			# Retain the source set for near shadows. Only StreetBuilding
			# combines groups of compatible signs, never glazing or foliage.
			transparent.append(surfaces[i])
			if _street_detail and not prop and _can_batch_sign(mat, source, i, surfaces[i]):
				signs.append(i)
			else:
				separate.append(surfaces[i])
			if prop or mat.resource_name.begins_with("Sign "):
				continue
			if mat.albedo_texture:
				masked.append(surfaces[i])
				continue
		var arrays := source.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_INDEX] == null:
			return null
		var stride := RenderingServer.mesh_surface_get_format_index_stride(
				source.surface_get_format(i), source.surface_get_array_len(i))
		var levels: Array = surfaces[i].get("lods", [])
		if levels.size() % 2 != 0 or stride not in [2, 4]:
			return null
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			glass.append(arrays, mat, levels, stride, 1.5)
			continue
		var polished := mat.roughness < 0.41
		# A second index buffer lets Godot shed fine trim and hardware as
		# their projected size falls, without another node or a camera loop.
		if prop:
			# Paloma's perforated top and collar have their own surfaces.
			# The deep iron below the slots needs only its outer frame once
			# the grate leaves the foreground.
			var detail := 0.65 if mat.resource_name == "Paloma deep iron" else 0.10
			street.append(arrays, mat, levels, stride, detail, 0.32 if polished else 0.65)
		else:
			if _street_detail:
				street.append(arrays, mat, levels, stride, 0.16 if polished else 0.32,
						0.60 if polished else 1.20, i in walls)
			# Retain the painted arches and boards right out to the skyline.
			# The coarsest imports can drop nearly all of a storefront's trim.
			var wall := i in walls
			distant.append(arrays, mat, levels, stride, 1.5 if polished or wall else 3.0, 0.0, wall)
	var result := Levels.new()
	if not street.indices.is_empty():
		result.street = ArrayMesh.new()
		var authored := separate if signs.size() >= 2 else transparent
		if not authored.is_empty():
			result.street.set("_surfaces", authored)
		if signs.size() >= 2:
			_add_signs(result.street, source, signs)
		street.commit(result.street, _opaque, 0.11 if prop else 0.18)
		result.street.custom_aabb = source.get_aabb()
		result.shadow = street.near_shadow(transparent, source.get_aabb(), 0.025 if prop else 0.06)
	if not distant.indices.is_empty():
		result.distant = ArrayMesh.new()
		if not masked.is_empty():
			result.distant.set("_surfaces", masked)
		distant.commit(result.distant, _opaque)
		glass.commit(result.distant, _glass)
		result.distant.custom_aabb = source.get_aabb()
	return result if result.street or result.distant else null

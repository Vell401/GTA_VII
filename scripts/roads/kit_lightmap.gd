extends RefCounted

## Blend the distant light pools on the actual deck meshes. A small spatial
## lookup bounds the fragment work even on an 800 m custom road. Positions
## and receiving heights are mesh-local, so exported networks can be moved.
const SHADER := preload("res://shaders/road_kit_lightmap.gdshader")
const Coastal := preload("res://scripts/world/coastal_lighting.gd")
const CELL := 12.0
const PER_CELL := 8

var copies: Array[MeshInstance3D] = []
var built := false


## Index projected light centres once per build. A deck can receive pools
## from other sections, including the opposite side of a junction.
class PoolGrid:
	const STEP := 64.0
	var sources: Array[Dictionary]
	var cells := {}
	var reach := 0.0

	func _init(lights: Array[Dictionary]) -> void:
		sources = lights
		for i in sources.size():
			var source := sources[i]
			cells.get_or_add(_cell(source.at), []).append(i)
			reach = maxf(reach, source.radius)

	static func _cell(point: Vector3) -> Vector2i:
		return Vector2i(floori(point.x / STEP), floori(point.z / STEP))

	func nearby(mesh: MeshInstance3D) -> Array[Dictionary]:
		# The atlas rounds its last cell up. Pad in deck space before
		# transforming so rotated and scaled instances keep every texel.
		var bounds := mesh.global_transform * mesh.mesh.get_aabb().grow(reach + CELL)
		var lo := _cell(bounds.position)
		var hi := _cell(bounds.end)
		if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) >= sources.size():
			return sources
		var indices := PackedInt32Array()
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				var key := Vector2i(x, z)
				if cells.has(key):
					for i: int in cells[key]:
						indices.append(i)
		# Keep the original accumulation order and tie breaks at PER_CELL.
		indices.sort()
		var result: Array[Dictionary] = []
		for i in indices:
			result.append(sources[i])
		return result


func clear() -> void:
	for copy in copies:
		if is_instance_valid(copy):
			# Detach the shared mesh before releasing per-surface shader overrides.
			copy.mesh = null
			copy.free()
	copies.clear()
	built = false


func display(network: Node3D, evening: bool) -> void:
	if not built and evening and network.is_inside_tree() and network.has_node("Fixtures"):
		_build(network)
	for copy in copies:
		if is_instance_valid(copy):
			copy.visible = evening


func _build(network: Node3D) -> void:
	var pieces := network.get_parent().get_node_or_null("Pieces")
	if not pieces:
		pieces = network.get_parent()
	var sources: Array[Dictionary] = []
	var meshes: Array[MeshInstance3D] = []
	_collect_markers(network.get_node("Fixtures"), sources)
	for piece in pieces.get_children():
		if not piece.has_meta(&"road_id"):
			continue
		_collect_markers(piece, sources)
		if piece is MeshInstance3D:
			meshes.append(piece)
		meshes.append_array(piece.find_children("*", "MeshInstance3D", true, false))
	var grid := PoolGrid.new(sources)
	for mesh in meshes:
		if mesh.mesh and not mesh.has_meta(&"road_lod"):
			_apply(mesh, grid.nearby(mesh))
	built = true


static func _collect_markers(branch: Node, sources: Array[Dictionary]) -> void:
	for marker: Marker3D in branch.find_children("*", "Marker3D", true, false):
		if not marker.is_in_group(&"road_kit_lamp"):
			continue
		var kind: String = marker.get_meta(&"fixture", "northspan")
		var optics: Dictionary = Coastal.KIT_FIXTURES.get(kind, Coastal.KIT_FIXTURES.northspan)
		var beam: Vector3 = (marker.global_basis * Vector3(marker.get_meta(&"beam"))).normalized()
		var height: float = marker.get_parent().get_meta(&"mount_height", optics.height)
		var floor_point := marker.global_position + beam * (height / maxf(.2, -beam.y))
		sources.append({"at": floor_point, "radius": optics.footprint})
		marker.set_meta(&"road_lightmap", true)


func _apply(original: MeshInstance3D, sources: Array[Dictionary]) -> void:
	if not original.mesh or original.mesh.get_surface_count() == 0:
		return
	var box := original.mesh.get_aabb()
	var origin := Vector2(box.position.x, box.position.z)
	var size := Vector2i(maxi(1, ceili(box.size.x / CELL)), maxi(1, ceili(box.size.z / CELL)))
	var tiles := {}
	for source in sources:
		var at := original.to_local(source.at)
		var reach: float = source.radius
		if at.y < box.position.y - 2.5 or at.y > box.end.y + 2.5:
			continue
		var at2 := Vector2(at.x, at.z) - origin
		var low := Vector2i(((at2 - Vector2.ONE * reach) / CELL).floor()).max(Vector2i.ZERO)
		var high := Vector2i(((at2 + Vector2.ONE * reach) / CELL).floor()).min(size - Vector2i.ONE)
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				var id := Vector2i(x, y)
				var middle := (Vector2(id) + Vector2.ONE * .5) * CELL
				var edge := middle + (at2 - middle).clamp(Vector2.ONE * -.5 * CELL, Vector2.ONE * .5 * CELL)
				if edge.distance_squared_to(at2) < reach * reach:
					tiles.get_or_add(id, []).append([middle.distance_squared_to(at2), Color(at.x, at.y, at.z, reach)])
	if tiles.is_empty():
		return
	var image := Image.create_empty(size.x * PER_CELL, size.y, false, Image.FORMAT_RGBAF)
	for id: Vector2i in tiles:
		var candidates: Array = tiles[id]
		if candidates.size() > PER_CELL:
			candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for i in mini(PER_CELL, candidates.size()):
			image.set_pixel(id.x * PER_CELL + i, id.y, candidates[i][1])
	var atlas := ImageTexture.create_from_image(image)
	var copy := _overlay(original)
	var materials := {}
	for i in original.mesh.get_surface_count():
		var base := original.get_active_material(i) as BaseMaterial3D
		if not materials.has(base):
			var material := ShaderMaterial.new()
			material.shader = SHADER
			material.set_shader_parameter("pools", atlas)
			material.set_shader_parameter("grid_origin", origin)
			if base:
				material.set_shader_parameter("surface_tint", base.albedo_color)
				if base.albedo_texture:
					material.set_shader_parameter("surface_texture", base.albedo_texture)
			materials[base] = material
		copy.set_surface_override_material(i, materials[base])
	if original.visibility_parent.is_empty():
		return
	var far := original.get_node_or_null(original.visibility_parent) as MeshInstance3D
	if not far or not far.has_meta(&"road_lod"):
		return
	var palette := far.get_active_material(0) as BaseMaterial3D
	if palette and palette.has_method(&"bind_road_pools") and palette.call(&"bind_road_pools", copy, far, atlas, origin):
		return
	# Both LODs occupy the same deck space. Sample the same light atlas
	# with the distant deck's single colour palette, once per lit point.
	var far_copy := _overlay(far)
	far_copy.visibility_range_begin = far.visibility_range_begin
	far_copy.visibility_range_begin_margin = far.visibility_range_begin_margin
	copy.visibility_parent = copy.get_path_to(far_copy)
	var light := ShaderMaterial.new()
	light.shader = SHADER
	light.set_shader_parameter("pools", atlas)
	light.set_shader_parameter("grid_origin", origin)
	light.set_shader_parameter("surface_texture", palette.albedo_texture)
	far_copy.material_override = light


func _overlay(deck: MeshInstance3D) -> MeshInstance3D:
	var copy := MeshInstance3D.new()
	copy.name = "DistantRoadLight"
	copy.mesh = deck.mesh
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	copy.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	deck.add_child(copy)
	copies.append(copy)
	return copy

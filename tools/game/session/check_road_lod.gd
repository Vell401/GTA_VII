extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const RoadLod := preload("res://scripts/game/session/road_lod.gd")
const Lighting := preload("res://scripts/roads/kit_lighting.gd")
const ASPHALT := "Fine charcoal road aggregate"
const WHITE := "White road paint"
const YELLOW := "Ochre centre line"

var errors: Array[String] = []
var plan := Document.new()
var original: Array[MeshInstance3D] = []
var surfaces := 0
var triangles := 0
var far_triangles := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	plan.add_road("avenue_straight_32", Vector3.ZERO)
	plan.add_road("avenue_straight_32", Vector3.RIGHT * 32)
	plan.add_road("avenue_street_t", Vector3.RIGHT * 88)
	plan.add_road("avenue_viaduct_span_32", Vector3(80, 14, 180), 33)
	for profile: String in ["avenue", "street", "rail", "avenue_viaduct", "highway", "avenue_mountain"]:
		var at := Vector3(0, 10 if profile == "avenue_viaduct" else 0, 100 * plan.layout.pieces.size())
		var curve := {"profile": profile, "a": [32, 0], "b": [56, 32], "end": [95, 4, 32], "reverse": true}
		_check(plan.add_road_pose("drawn", Transform3D(Basis(Vector3.UP, .4), at), curve) >= 0, profile)
	var span := {"profile": "rail", "a": [32, 0], "b": [64, 32], "end": [96, 3, 32], "piers": [12, 38, 85]}
	plan.add_road_pose("drawn", Transform3D(Basis.IDENTITY, Vector3(0, 11.5, 1200)), span)
	var flat := {"profile": "avenue", "a": [96, 0], "b": [192, 0], "end": [288, 0, 0]}
	plan.add_road_pose("drawn", Transform3D(Basis.IDENTITY, Vector3(0, 0, 1300)), flat)
	var count := plan.layout.pieces.size()
	plan.add_road("canal_32", Vector3(0, 0, 1400))
	plan.add_road("avenue_straight_32", Vector3(0, 0, 1500))
	if plan.bind_stage(stage) != OK:
		push_error("Road fixture could not be built")
		quit(1)
		return
	var sources: Array[Mesh] = []
	for i in count:
		var id: String = plan.layout.pieces[i].id
		var mesh := plan.node_for("road", i).get_node("Deck" if id == "drawn" else id) as MeshInstance3D
		original.append(mesh)
		sources.append(mesh.mesh)
		surfaces += mesh.mesh.get_surface_count()
		for j in mesh.mesh.get_surface_count():
			triangles += (mesh.mesh as ArrayMesh).surface_get_array_index_len(j) / 3
	var collider := original[0].get_node("RoadCollision").get_child(0) as CollisionShape3D
	var shape := collider.shape
	plan.node_for("road", count + 1).get_node("avenue_straight_32").visible = false
	var lod := RoadLod.new()
	lod.attach(plan)
	for i in count:
		_check(original[i].mesh == sources[i], "Full detail source %d" % i)
		_check_pair(i, lod)
	_check(not plan.node_for("road", count).has_node("DistantRoad"), "Keep the canal's water override")
	_check(not plan.node_for("road", count + 1).has_node("DistantRoad"), "Leave hidden geometry hidden")
	_check(_far(0).mesh == _far(1).mesh, "Repeated fixed sections share one mesh")
	_check(far_triangles < triangles / 3, "Meaningful triangle reduction")
	_check(collider.shape == shape and not collider.disabled, "Preserve the original collider")
	_check(plan.node_for("road", 3).has_node("PierFoundations/PierCollision"), "Tall deck foundation")
	_check_light(stage)
	await physics_frame
	await physics_frame
	for x: float in [31.95, 32.05]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(x, 2, 0), Vector3(x, -1, 0), 1)
		var hit := stage.get_world_3d().direct_space_state.intersect_ray(query)
		_check(not hit.is_empty() and hit.normal.y > .99, "Continuous driving surface")
	_check_reentry()
	_check_masks()
	stage.free()
	print("ROAD_LOD ", JSON.stringify({"sections": count, "surfaces": surfaces, "far_surfaces": count,
			"triangles": triangles, "far_triangles": far_triangles, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _far(i: int) -> MeshInstance3D:
	return plan.node_for("road", i).get_node_or_null("DistantRoad") as MeshInstance3D


func _check_masks() -> void:
	# Use an existing deck with one masked material. Both documents share
	# the mesh, just like a play session entered from the editor.
	var source := original[0].mesh.duplicate() as ArrayMesh
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	source.surface_set_material(1, glass)
	var lens := ShaderMaterial.new()
	lens.shader = RoadLod.STATION_LENS
	source.surface_set_material(2, lens)
	var stages := Node3D.new()
	var preview: Document
	var shared: Mesh
	for doc: Document in [Document.new(), Document.new()]:
		doc.add_road("avenue_straight_32", Vector3.ZERO)
		var stage := Node3D.new()
		stages.add_child(stage)
		_check(doc.bind_stage(stage) == OK, "Bind masked deck")
		var road := doc.node_for("road", 0)
		var deck := road.get_node("avenue_straight_32") as MeshInstance3D
		deck.mesh = source
		var lod := RoadLod.new()
		lod.attach(doc, preview)
		lod.attach(doc, preview)
		var caster := deck.get_node_or_null("NearRoadShadows") as MeshInstance3D
		_check(not road.has_node("DistantRoad") and deck.mesh == source and deck.visibility_parent.is_empty(),
				"Masked deck keeps its full-detail visible mesh")
		_check(caster and caster.visibility_parent.is_empty() and caster.mesh.get_surface_count() == 2
				and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and deck.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				and caster.mesh.surface_get_material(0) == glass
				and caster.mesh.surface_get_arrays(0) == source.surface_get_arrays(1)
				and caster.mesh.get_aabb() == source.get_aabb() and (not shared or shared == caster.mesh),
				"Share one opaque pass and preserve the original alpha mask")
		if caster:
			shared = caster.mesh
			RoadLod.set_merged_shadows(doc, false)
			_check(not caster.visible and deck.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
					"Restore native masked shadows")
		preview = doc
	stages.free()


func _check_reentry() -> void:
	var replay := Document.new()
	replay.layout.pieces = plan.layout.pieces.duplicate(true)
	# Change the palette order and force upload of a full batch plus a tail.
	for i in RoadLod.BATCH_SIZE:
		replay.layout.pieces.append({"id": "drawn", "pose": Transform3D(Basis.IDENTITY, Vector3(i * 32, 0, 1700)),
				"curve": {"profile": "street", "a": [10, 0], "b": [20, 0], "end": [32, 0, 0]}})
	replay.layout.pieces.reverse()
	replay.layout.rebuild_ports()
	var stage := Node3D.new()
	_check(replay.bind_stage(stage) == OK, "Rebuild district")
	var road := replay.node_for("road", replay.layout.pieces.size() - 5)
	_check(not road.has_node("DistantRoad") and road.get_node("Deck").visibility_parent.is_empty(),
			"No distant nodes in an editor copy")
	var lod := RoadLod.new()
	lod.attach(replay)
	for i in RoadLod.BATCH_SIZE:
		_check(replay.node_for("road", i).has_node("DistantRoad"), "Complete upload of batch at %d" % i)
	var mesh := road.get_node("DistantRoad").mesh as ArrayMesh
	_check(mesh.surface_get_array_index_len(0) == (_far(4).mesh as ArrayMesh).surface_get_array_index_len(0),
			"Independent template levels across districts")
	_check_paint(4, mesh.surface_get_arrays(0), lod)
	stage.free()


func _check_pair(i: int, lod: RoadLod) -> void:
	var near := original[i]
	var far := _far(i)
	_check(far != null, "Missing distant section %d" % i)
	if not far:
		return
	var mesh := far.mesh as ArrayMesh
	var box := near.mesh.get_aabb()
	_check(near.get_node_or_null(near.visibility_parent) == far and far.transform == near.transform
			and mesh.custom_aabb == box, "Consistent culling and placement %d" % i)
	_check(far.visibility_range_begin - far.visibility_range_begin_margin > 180 + box.size.length() * .5
			and far.visibility_range_begin_margin > 0 and far.visibility_range_end == 0,
			"Full detail through the farthest port, no cutoff at altitude %d" % i)
	_check(mesh.get_surface_count() == 1 and far.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			"Single shaded pass %d" % i)
	var caster := near.get_node_or_null("NearRoadShadows") as MeshInstance3D
	if plan.layout.pieces[i].id == "drawn":
		_check(not caster and near.cast_shadow == far.cast_shadow, "Keep the original curved silhouette %d" % i)
	else:
		_check(caster and caster.mesh.get_surface_count() == 1 and caster.get_node_or_null(caster.visibility_parent) == far
				and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and near.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"One shadow pass at full detail %d" % i)
	far_triangles += mesh.surface_get_array_index_len(0) / 3
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var positions := {}
	for j in points.size():
		positions[Vector3i((points[j] * 1000).round())] = true
	var piece := plan.layout.pieces[i]
	if piece.id != "drawn" or piece.curve.profile != "rail":
		_check_paint(i, arrays, lod)
	# All socket coordinates on the deck, lane lines and structural beams
	# must match the imported or bent near section to the millimetre.
	for surface in near.mesh.get_surface_count():
		var mat := near.get_active_material(surface)
		if mat.resource_name not in [ASPHALT, WHITE, YELLOW,
				"Sea green box girder steel", "Salt washed pier concrete"]:
			continue
		var uv: Vector2 = lod._swatches[mat.resource_name]
		_check(colors.has(uv), "Missing %s finish on %d" % [mat.resource_name, i])
		var base := mat.get_meta(&"road_palette", mat) as BaseMaterial3D
		var texel := floori(uv.x * RoadLod.PALETTE_SIZE)
		var albedo := lod._albedo.get_pixel(texel, 0)
		var orm := lod._orm.get_pixel(texel, 0)
		var tint := base.albedo_color.darkened(.11) if base.albedo_texture else base.albedo_color
		var diff := albedo - tint
		_check(Vector3(diff.r, diff.g, diff.b).length() < .008 and absf(orm.g - base.roughness) < .004
				and absf(orm.b - base.metallic) < .004, "Distant palette for %s" % mat.resource_name)
		var source := near.mesh.surface_get_arrays(surface)
		var v: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var missed := 0
		for slot in Document.Layout.ports_for(piece):
			var socket := Document.Layout.port_transform(slot)
			for index: int in source[Mesh.ARRAY_INDEX]:
				var p := v[index]
				if absf(socket.basis.x.dot(p - socket.origin)) < .0001:
					if not positions.has(Vector3i((p * 1000).round())):
						missed += 1
		_check(missed == 0, "%d unmatched %s port vertices on %d" % [missed, mat.resource_name, i])


func _check_paint(i: int, arrays: Array, lod: RoadLod) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var asphalt := PackedVector3Array()
	var paint := PackedVector3Array()
	for j in range(0, indices.size(), 3):
		var a := indices[j]
		if normals[a].y < .8:
			continue
		var color := colors[a]
		if color == lod._swatches[ASPHALT]:
			for k in 3:
				asphalt.append(points[indices[j + k]])
		elif color == lod._swatches[YELLOW] or color == lod._swatches[WHITE]:
			var center := (points[a] + points[indices[j + 1]] + points[indices[j + 2]]) / 3.0
			paint.append(center)
			for k in 3:
				paint.append(center.lerp(points[indices[j + k]], .95))
	var misses := 0
	for p in paint:
		var gap := INF
		for j in range(0, asphalt.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(p + Vector3.UP, Vector3.DOWN,
					asphalt[j], asphalt[j + 1], asphalt[j + 2])
			if hit != null:
				gap = minf(gap, p.y - hit.y)
		if gap < .004 or gap > .028:
			misses += 1
	_check(not paint.is_empty() and misses == 0, "%d missing or displaced paint samples on %d" % [misses, i])


func _check_light(stage: Node3D) -> void:
	var network := stage.get_node("EditableCity/RoadLighting") as Lighting
	var lightmap := network._lightmap
	var deck := _far(0)
	var palette := deck.get_active_material(0) as BaseMaterial3D
	_check(not deck.material_override and not deck.has_node("DistantRoadLight")
			and not (palette as RoadLod.Palette)._pool_shader, "No daytime lighting pass or shader load")
	lightmap.display(network, true)
	var near := original[0].get_node("DistantRoadLight") as MeshInstance3D
	var overlay := deck.get_node_or_null("DistantRoadLight") as MeshInstance3D
	var fused := RenderingServer.get_current_rendering_method() == "forward_plus"
	var far := deck if fused else overlay
	_check(far and (not overlay if fused else lightmap.copies.has(overlay)), "Only one far lighting path")
	if not far:
		return
	var detail := near.get_active_material(0) as ShaderMaterial
	var merged := far.material_override as ShaderMaterial
	_check(lightmap.copies.has(near) and near.visible and far.visible
			and near.get_node_or_null(near.visibility_parent) == far, "Mutually exclusive evening passes")
	_check(far.visibility_range_begin == _far(0).visibility_range_begin
			and far.visibility_range_begin_margin == _far(0).visibility_range_begin_margin
			and far.mesh == _far(0).mesh, "Evening geometry and hysteresis")
	_check(detail.get_shader_parameter("pools") == merged.get_shader_parameter("pools")
			and detail.get_shader_parameter("grid_origin") == merged.get_shader_parameter("grid_origin")
			and palette.albedo_texture == merged.get_shader_parameter("surface_texture"), "Shared pool atlas and palette")
	if fused:
		_check(palette.orm_texture == merged.get_shader_parameter("surface_orm")
				and palette.emission_texture == merged.get_shader_parameter("surface_emission"),
				"Preserve distant roughness, metal and emission")
	var size := lightmap.copies.size()
	_check(not original[0].has_node("NearRoadShadows/DistantRoadLight"), "No light pools on the shadow pass")
	lightmap.display(network, false)
	_check(not near.visible and (not overlay or not overlay.visible) and deck.get_active_material(0) == palette,
			"Daylight restores the shared palette and disables light overlays")
	lightmap.display(network, true)
	_check(lightmap.copies.size() == size and far.material_override == merged, "Reuse evening lighting")
	var released := weakref(merged) as WeakRef
	merged = null
	lightmap.clear()
	_check(not is_instance_valid(near) and not deck.material_override and not released.get_ref(),
			"Release the distant light material on a road revision")

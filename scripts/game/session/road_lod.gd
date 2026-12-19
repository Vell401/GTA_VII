extends RefCounted

## Build one distant pass per deck on live instances. A plan export
## instantiates its own sections, without any of these render-only nodes.
const Document := preload("res://tools/city_editor/document.gd")
const Drawn := preload("res://scripts/roads/drawn_road.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const STATION_LENS := preload("res://shaders/street_lamp_lens.gdshader")
const RANGE := 210.0
const MARGIN := 16.0
const PALETTE_SIZE := 256
const BATCH_SIZE := 24
const LARGE_PLAN := Document.Catalog.Streetscape.LARGE_PLAN

var _fixed: Dictionary[ArrayMesh, ArrayMesh] = {}
var _shadows: Dictionary[ArrayMesh, ArrayMesh] = {}
var _templates: Dictionary[String, Template] = {}
var _merge_shadows: bool
var _editor_root := 0
var _material := Palette.new()
var _swatches: Dictionary[String, Vector2] = {}
var _albedo := Image.create_empty(PALETTE_SIZE, 1, false, Image.FORMAT_RGBA8)
var _orm := Image.create_empty(PALETTE_SIZE, 1, false, Image.FORMAT_RGB8)
var _emission := Image.create_empty(PALETTE_SIZE, 1, false, Image.FORMAT_RGB8)


func _init(merge_shadows := true) -> void:
	_merge_shadows = merge_shadows


## Keep the shared daytime palette. At dusk only, each deck samples its own
## lamp atlas during the existing opaque pass. Its near overlay follows the
## actual LOD switch, including the same hysteresis when moving backwards.
class Palette extends ORMMaterial3D:
	var _pool_shader: Shader

	func bind_road_pools(near: MeshInstance3D, far: MeshInstance3D, atlas: Texture2D, origin: Vector2) -> bool:
		if RenderingServer.get_current_rendering_method() != "forward_plus" or far.material_override:
			return false
		if not _pool_shader:
			_pool_shader = load("res://scripts/game/session/road_lod_lit.gdshader")
			if not _pool_shader:
				return false
		var lit := ShaderMaterial.new()
		lit.shader = _pool_shader
		lit.set_shader_parameter("surface_texture", albedo_texture)
		lit.set_shader_parameter("surface_orm", orm_texture)
		lit.set_shader_parameter("surface_emission", emission_texture)
		lit.set_shader_parameter("pools", atlas)
		lit.set_shader_parameter("grid_origin", origin)
		near.visibility_parent = near.get_path_to(far)
		var sync := func() -> void:
			if is_instance_valid(far):
				far.material_override = lit if near.is_visible_in_tree() else null
		near.visibility_changed.connect(sync)
		near.tree_entered.connect(sync)
		near.tree_exiting.connect(far.set_material_override.bind(null))
		sync.call()
		return true


## The near shadow pass of a fixed section can combine opaque surfaces
## without changing any position, including the raised tactile paving.
## All instances of that section share this one extra index/vertex buffer.
class Shadow:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	func append(arrays: Array, mat: Material) -> void:
		var start := points.size()
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in faces:
			indices.append(start + i)
		# RoadWear shades both faces. Keep the same coverage for shadows
		# without making every pier and kerb in the combined pass two-sided.
		if mat.has_meta(&"road_palette") or (mat is BaseMaterial3D and mat.cull_mode == BaseMaterial3D.CULL_DISABLED):
			for i in range(faces.size() - 1, -1, -1):
				indices.append(start + faces[i])

	func commit(bounds: AABB, masks: Array = []) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		if not masks.is_empty():
			mesh.set("_surfaces", masks)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.custom_aabb = bounds
		return mesh


class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func append(arrays: Array, mat: String, uv: Vector2, subset: PackedInt32Array, compact := false) -> void:
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var offset := points.size()
		var small := mat in ["Ochre tactile pavers", "Storm drain iron", "Inset drain shadow",
				"Amber reflector film", "Pearl reflector film"]
		var stone := mat.contains("sandstone ")
		if not compact and not small and not stone:
			points.append_array(positions)
			normals.append_array(directions)
			var coords := PackedVector2Array()
			coords.resize(positions.size())
			coords.fill(uv)
			uvs.append_array(coords)
			for index in subset:
				indices.append(offset + index)
			return
		# Preserve the backing tiles and ironwork. The studs, grate slots
		# and individual bolts are subpixel at the closest switch distance.
		var remap := PackedInt32Array()
		remap.resize(positions.size())
		remap.fill(-1)
		for i in range(0, subset.size(), 3):
			var a := subset[i]
			if small:
				var p := positions[a]
				var area := (positions[subset[i + 1]] - p).cross(positions[subset[i + 2]] - p)
				if area.length_squared() < .004:
					continue
			if stone and directions[a].z < .94:
				continue
			for j in 3:
				var index := subset[i + j]
				if remap[index] < 0:
					remap[index] = points.size()
					points.append(positions[index])
					normals.append(directions[index])
					uvs.append(uv)
				indices.append(remap[index])

	func commit(material: Material, bounds: AABB) -> ArrayMesh:
		if indices.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		mesh.custom_aabb = bounds
		return mesh


## Find the two transverse edges of a connected longitudinal face.
## The bending rings add vertices every 1.5 m, even on level tangents.
## Resample only planar strips with all four original corners intact.
class Strip:
	var a := Vector3.INF
	var b: Vector3
	var c := -Vector3.INF
	var d: Vector3
	var normal: Vector3
	var uv: Vector2
	var twice_area := 0.0

	func edge(p: Vector3, q: Vector3, x: float) -> void:
		if absf(p.x - q.x) > .0001:
			return
		if p.x < a.x and x > p.x:
			a = p
			b = q
		if p.x > c.x and x < p.x:
			c = q
			d = p

	func complete() -> bool:
		if c.x - a.x < 2.0:
			return false
		var left := (c - a).cross(b - a)
		var right := (d - c).cross(b - c)
		return left.normalized().dot(normal) > .999 and right.normalized().dot(normal) > .999 and (
				absf(twice_area - left.length() - right.length()) < .0002)


class Template extends Batch:
	var strips: Array[Strip] = []
	var length: float
	var levels: Dictionary[int, Batch] = {}

	static func _root(groups: PackedInt32Array, i: int) -> int:
		while groups[i] != i:
			i = groups[i]
		return i

	func reduce(arrays: Array, mat: String, uv: Vector2) -> void:
		var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var roots := PackedInt32Array(range(p.size()))
		for i in range(0, ids.size(), 3):
			var root := _root(roots, ids[i])
			roots[_root(roots, ids[i + 1])] = root
			roots[_root(roots, ids[i + 2])] = root
		var candidates: Dictionary[int, Strip] = {}
		for i in range(0, ids.size(), 3):
			var root := _root(roots, ids[i])
			if not candidates.has(root):
				candidates[root] = Strip.new()
			var strip := candidates[root]
			var a := p[ids[i]]
			var b := p[ids[i + 1]]
			var c := p[ids[i + 2]]
			strip.normal = n[ids[i]]
			strip.twice_area += (b - a).cross(c - a).length()
			strip.edge(a, b, c.x)
			strip.edge(b, c, a.x)
			strip.edge(c, a, b.x)
		for key: int in candidates.keys():
			var strip := candidates[key]
			if mat == "Petrol blue steel" and strip.twice_area < .08:
				# Skip whole fastener faces, never single triangles of a post.
				continue
			if strip.complete():
				strip.uv = uv
				strips.append(strip)
			else:
				candidates.erase(key)
		var keep := PackedInt32Array()
		for i in range(0, ids.size(), 3):
			if not candidates.has(_root(roots, ids[i])):
				keep.append(ids[i])
				keep.append(ids[i + 1])
				keep.append(ids[i + 2])
		append(arrays, mat, uv, keep, true)

	func level(steps: int) -> Batch:
		if levels.has(steps):
			return levels[steps]
		var result := Batch.new()
		result.points = points.duplicate()
		result.normals = normals.duplicate()
		result.uvs = uvs.duplicate()
		result.indices = indices.duplicate()
		for strip in strips:
			var first := floori(strip.a.x * steps / length)
			var last := ceili(strip.c.x * steps / length)
			for i in range(first, last + 1):
				var t := clampf(inverse_lerp(strip.a.x, strip.c.x, length * i / steps), 0.0, 1.0)
				var j := result.points.size()
				result.points.append(strip.a.lerp(strip.c, t))
				result.points.append(strip.b.lerp(strip.d, t))
				result.normals.append(strip.normal)
				result.normals.append(strip.normal)
				result.uvs.append(strip.uv)
				result.uvs.append(strip.uv)
				if i > first:
					result.indices.append_array(PackedInt32Array([j - 2, j - 1, j, j, j - 1, j + 1]))
		levels[steps] = result
		return result


## Use DrawnRoad's station and footing functions directly on the reduced
## template. This avoids reading each deformed mesh back from the GPU.
class Bend:
	var curve: RoadCurve
	var tile: Batch

	func _init(path: RoadCurve, template: Batch) -> void:
		curve = path
		tile = template

	func build() -> Batch:
		var batch := Batch.new()
		var repeats := curve.repetitions()
		batch.points.resize(repeats * tile.points.size())
		batch.normals.resize(batch.points.size())
		batch.indices.resize(repeats * tile.indices.size())
		for k in repeats:
			var frames: Dictionary[float, Transform3D] = {}
			var normals: Dictionary[float, Basis] = {}
			var offset := k * tile.points.size()
			for i in tile.points.size():
				var p := tile.points[i]
				if not frames.has(p.x):
					var frame := curve.tile_frame(k, p.x)
					frames[p.x] = frame
					normals[p.x] = frame.basis.inverse().transposed()
				batch.points[offset + i] = curve.vertex_at(frames[p.x], p)
				batch.normals[offset + i] = (normals[p.x] * tile.normals[i]).normalized()
			var first := k * tile.indices.size()
			for i in tile.indices.size():
				batch.indices[first + i] = offset + tile.indices[i]
			batch.uvs.append_array(tile.uvs)
		return batch


## Call only after a road revision. Once a plan crosses the threshold,
## undoing and redoing its last road should not rebuild all the other decks.
func refresh(plan: Document) -> void:
	if _editor_root and (not is_instance_valid(plan._content) or plan._content.get_instance_id() != _editor_root):
		_editor_root = 0
		_fixed.clear()
		_shadows.clear()
		_templates.clear()
		_swatches.clear()
		_emission.fill(Color.BLACK)
		_material = Palette.new()
	if not is_instance_valid(plan._content) or (not _editor_root and plan.layout.pieces.size() < LARGE_PLAN):
		return
	_editor_root = plan._content.get_instance_id()
	attach(plan)


func attach(plan: Document, preview: Document = null) -> void:
	if not is_instance_valid(plan._content):
		return
	var colors := _swatches.size()
	var bends: Array[Bend] = []
	var decks: Array[MeshInstance3D] = []
	for i in plan.layout.pieces.size():
		var piece := plan.layout.pieces[i]
		var road := plan.node_for("road", i)
		# Only the imported road itself or DrawnRoad's deck. Fittings,
		# platform signs, vehicles and extended foundations are independent.
		var path := NodePath("Deck" if piece.id == "drawn" else piece.id)
		var original := road.get_node_or_null(path) as MeshInstance3D
		if not original or not original.visible or not original.visibility_parent.is_empty():
			continue
		if original.has_node("NearRoadShadows") or original.visibility_range_begin > 0 or original.visibility_range_end > 0:
			continue
		var source := original.mesh as ArrayMesh
		if not source or source.get_surface_count() < 4 or _has_overrides(original):
			continue
		# Playing a plan duplicates the nodes but normally shares the original
		# mesh. Reuse its exact far geometry and palette, never its scene nodes.
		if preview:
			var other := preview.node_for("road", i)
			var near := other.get_node_or_null(path) as MeshInstance3D if other else null
			var far := other.get_node_or_null("DistantRoad") as MeshInstance3D if other else null
			if near and near.mesh == source:
				var caster := near.get_node_or_null("NearRoadShadows") as MeshInstance3D
				if far and far.has_meta(&"road_lod"):
					_attach_pair(original, far.mesh, caster.mesh if caster else null)
					continue
				if caster and caster.has_meta(&"road_lod"):
					_attach_shadow(original, caster.mesh)
					continue
		if piece.id == "drawn":
			var curve := Document.Layout.alignment(piece)
			var tile := _tile(curve, piece.curve, source)
			if tile:
				bends.append(Bend.new(curve, tile))
				decks.append(original)
		else:
			if not _fixed.has(source):
				_fixed[source] = _fixed_mesh(source)
			if _fixed[source]:
				_attach_pair(original, _fixed[source], _shadows.get(source))
			elif _shadows.has(source):
				_attach_shadow(original, _shadows[source])
	# Upload the previous batch on the main thread while workers bend
	# the next one. Release scratch buffers as we go.
	var ready: Array[Batch] = []
	for first in range(0, bends.size(), BATCH_SIZE):
		var pending := bends.slice(first, first + BATCH_SIZE)
		var outputs: Array[Batch] = []
		outputs.resize(pending.size())
		var task := func(i: int) -> void:
			outputs[i] = pending[i].build()
		var group := WorkerThreadPool.add_group_task(task, pending.size(), 3)
		_upload(decks, first - ready.size(), ready)
		WorkerThreadPool.wait_for_group_task_completion(group)
		ready = outputs
	_upload(decks, bends.size() - ready.size(), ready)
	if colors != _swatches.size():
		_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_material.albedo_texture = ImageTexture.create_from_image(_albedo)
		_material.orm_texture = ImageTexture.create_from_image(_orm)
		_material.emission_enabled = true
		_material.emission_texture = ImageTexture.create_from_image(_emission)


func _upload(decks: Array[MeshInstance3D], first: int, batches: Array[Batch]) -> void:
	for i in batches.size():
		var deck := decks[first + i]
		var mesh := batches[i].commit(_material, deck.mesh.get_aabb())
		if mesh:
			_attach_pair(deck, mesh)


static func _has_overrides(deck: MeshInstance3D) -> bool:
	if deck.material_override or deck.material_overlay:
		return true
	for i in deck.get_surface_override_material_count():
		if deck.get_surface_override_material(i):
			return true
	return false


func _attach_pair(original: MeshInstance3D, mesh: ArrayMesh, shadow: ArrayMesh = null) -> void:
	var distant := MeshInstance3D.new()
	distant.name = "DistantRoad"
	distant.set_meta(&"road_lod", true)
	distant.mesh = mesh
	distant.transform = original.transform
	distant.layers = original.layers
	distant.cast_shadow = original.cast_shadow
	# Distance culling is centre-based. A player near either end of
	# an 800 m bend must still see the entire full-detail carriageway.
	distant.visibility_range_begin = RANGE + original.mesh.get_aabb().size.length() * .5
	distant.visibility_range_begin_margin = MARGIN
	original.get_parent().add_child(distant)
	original.visibility_parent = original.get_path_to(distant)
	original.visibility_changed.connect(_mirror_visibility.bind(original, distant))
	_attach_shadow(original, shadow, distant)


func _attach_shadow(original: MeshInstance3D, shadow: ArrayMesh, distant: MeshInstance3D = null) -> void:
	if shadow and original.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		var caster := MeshInstance3D.new()
		caster.name = "NearRoadShadows"
		caster.set_meta(&"road_lod", true)
		caster.mesh = shadow
		caster.layers = original.layers
		caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		original.add_child(caster)
		if distant:
			caster.visibility_parent = caster.get_path_to(distant)
		_switch_shadows(original, caster, _merge_shadows)


static func _mirror_visibility(near: MeshInstance3D, far: MeshInstance3D) -> void:
	if is_instance_valid(far):
		far.visible = near.visible


static func _switch_shadows(near: MeshInstance3D, caster: MeshInstance3D, enabled: bool) -> void:
	near.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if enabled
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	caster.visible = enabled


static func set_merged_shadows(plan: Document, enabled: bool) -> void:
	if not is_instance_valid(plan._content):
		return
	for caster: MeshInstance3D in plan._content.find_children("NearRoadShadows", "MeshInstance3D", true, false):
		_switch_shadows(caster.get_parent(), caster, enabled)


## A single UV per authored finish also lets the evening pool shader
## sample the same albedo, including white markings on dark asphalt.
func _swatch(material: Material) -> Vector2:
	var mat := material.get_meta(&"road_palette", material) as BaseMaterial3D
	if not mat or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return Vector2.INF
	if not _swatches.has(mat.resource_name):
		var i := _swatches.size()
		if i >= PALETTE_SIZE:
			return Vector2.INF
		# Northspan's concrete texture modulates paint by a 199–255 mask.
		var color := mat.albedo_color.darkened(.11) if mat.albedo_texture else mat.albedo_color
		_albedo.set_pixel(i, 0, color)
		_orm.set_pixel(i, 0, Color(1, mat.roughness, mat.metallic))
		if mat.emission_enabled:
			_emission.set_pixel(i, 0, mat.emission * mat.emission_energy_multiplier)
		_swatches[mat.resource_name] = Vector2((i + .5) / PALETTE_SIZE, .5)
	return _swatches[mat.resource_name]


func _fixed_mesh(source: ArrayMesh) -> ArrayMesh:
	var batch := Batch.new()
	var shadow := Shadow.new()
	var masks := []
	var raw: Array = []
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i)
		if not mat or source.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return null
		# Glass and signs need their original alpha, UVs and culling. Keep
		# the visible deck at full detail and merge only opaque shadows.
		if mat is BaseMaterial3D and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			if raw.is_empty():
				raw = source.get("_surfaces")
				for surface: Dictionary in raw:
					if not surface.get("lods", []).is_empty():
						return null
			masks.append(raw[i])
			continue
		var uv := Vector2.ZERO
		if masks.is_empty():
			uv = _swatch(mat)
			if not uv.is_finite():
				return null
		elif not (mat is BaseMaterial3D and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
				or mat is ShaderMaterial and (mat.has_meta(&"road_palette") or mat.shader == STATION_LENS)):
			return null
		var arrays := source.surface_get_arrays(i)
		if arrays.is_empty() or arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_INDEX] == null:
			return null
		shadow.append(arrays, mat)
		if not masks.is_empty() or mat.resource_name == "Sealed sidewalk joint":
			continue
		batch.append(arrays, mat.resource_name, uv, arrays[Mesh.ARRAY_INDEX])
	if source.get_surface_count() > masks.size() + 1:
		_shadows[source] = shadow.commit(source.get_aabb(), masks)
	return batch.commit(_material, source.get_aabb()) if masks.is_empty() else null


func _tile(curve: RoadCurve, course: Dictionary, source: ArrayMesh) -> Batch:
	# Leave canal water, bespoke tunnels and unsupported surfaces alone.
	if curve.profile not in ["avenue", "street", "alley", "rail", "highway", "avenue_viaduct",
			"viaduct", "mountain", "avenue_mountain"]:
		return null
	# Only reuse a template already prepared for the full-detail deck.
	# A standalone beam has a different cross-section from a rail avenue,
	# even though both originate in the same Northspan asset.
	var key := curve.template_id
	if course.has("piers"):
		key = "span" if course.piers.is_empty() else "span_with_pier"
	if not Drawn._templates.has(key):
		return null
	var surfaces: Array = Drawn._templates[key].surfaces
	if source.get_surface_count() != surfaces.size():
		# A trench has extra non-repeating retaining walls.
		return null
	if not _templates.has(key):
		var tile := Template.new()
		tile.length = curve.tile_length()
		for surface: Dictionary in surfaces:
			var mat: Material = surface.material
			if mat.resource_name == "Sealed sidewalk joint":
				continue
			var uv := _swatch(mat)
			if not uv.is_finite():
				return null
			tile.reduce(surface.arrays, mat.resource_name, uv)
		_templates[key] = tile
	var repeats := curve.repetitions()
	# Chord sag is about step² / (8 * radius). The smoothstep grade has
	# second derivative at most 6 * rise / length². Keep its interpolation
	# error near 4 mm, well below the 16 mm offset of the lane markings.
	var step := .5 * sqrt(curve.radius)
	if absf(curve.rise) > .001:
		step = minf(step, .075 * curve.length / sqrt(absf(curve.rise)))
	var steps := clampi(ceili(curve.length / (repeats * step)), 1, 24)
	return _templates[key].level(steps)

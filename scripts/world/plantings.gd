extends Node3D

## The plan stores brush strokes in map coordinates. Replaying a stroke uses
## the same catalogue meshes, road profiles and height field in all three modes.
const Street := preload("res://scripts/streetscape/streetscape_builder.gd")
const HorizonCanopy := preload("res://scripts/streetscape/trees/horizon_canopy.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const Catalog := preload("res://tools/city_editor/catalog.gd")
const Paving := preload("res://scripts/world/paving_patch.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const TILE := 160.0
const MAX_SAMPLES := 8192
const MIN_STEP := .5
const MAX_RADIUS := 64
const RESTRICT_VARIANTS := {"live_oak": [0, 2], "jacaranda": [1, 3], "fan_palm": [2], "tall_palm": [1]}

var _tiles := {}
var _templates := {}
var _large_plan := false
var _probes: PlacementProbes
var _neighbors := {}
var _strokes: Array[Dictionary] = []
var _brush: WeakRef
var count := 0


func _init() -> void:
	name = "Plantings"


static func validate(row: Dictionary) -> bool:
	if not row.get("erase", false) is bool or not row.get("points") is Array \
			or row.points.is_empty() or row.points.size() > Terrain.MAX_POINTS \
			or not Terrain._number(row.get("radius"), .5, MAX_RADIUS):
		return false
	var length := 0.0
	for i in row.points.size():
		if not Terrain._pair(row.points[i], -Terrain.LIMIT, Terrain.LIMIT): return false
		if i: length += Terrain._xz(row.points[i]).distance_to(Terrain._xz(row.points[i - 1]))
	if row.get("erase", false): return true
	if not row.get("species") is Array or row.species.is_empty() or row.species.size() > Catalog.PLANTS.size() \
			or row.get("pattern", "scatter") not in ["scatter", "row"] \
			or not Terrain._number(row.get("spacing"), MIN_STEP, 48) \
			or not Terrain._number(row.get("scale", 1), .25, 2) \
			or not Terrain._number(row.get("variation", .18), 0, .5) \
			or not Terrain._number(row.get("seed", 1), 0, 2147483647) or row.get("seed", 1) != int(row.get("seed", 1)):
		return false
	for id: Variant in row.species:
		if not id is String or Site.kind_for(id) not in Street.PLANTS:
			return false
	var radius: float = row.radius
	var spacing: float = row.spacing
	if row.get("pattern") == "row": return length / spacing + 1 <= MAX_SAMPLES
	return (PI * radius * radius + 2 * radius * length) / (spacing * spacing) <= MAX_SAMPLES


# One site has a fixed grade. Adjacent slope probes commonly read the
# same one-metre lattice vertices. Keep a small window at full precision.
class GroundSamples extends Terrain:
	var _recent := PackedVector2Array()
	var _heights := PackedFloat64Array()

	func _init(layout, rows: Array, basins: Array) -> void:
		super(layout, rows, basins)
		_recent.resize(256)
		_recent.fill(Vector2.INF)
		_heights.resize(256)

	func sample(point: Vector2, before := -1, grade: RoadGrade = roads) -> float:
		if before >= 0 or grade != roads:
			return super.sample(point, before, grade)
		var slot := (int(point.x) & 15) | ((int(point.y) & 15) << 4)
		if _recent[slot] != point:
			_recent[slot] = point
			_heights[slot] = super.sample(point, before, grade)
		return _heights[slot]


class Site:
	# Trunk neighbours and terrain profiles have different useful cell sizes.
	const CELL := 8.0
	const EMPTY := []
	const SLOPE_AXES := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	const REGION := Terrain.TILE * 2
	const MAX_REGIONS := 64
	const SPACE := {"italian_cypress": .62, "shrub": .4, "agave": .35, "dune_grass": .16}
	var _terrain: Terrain
	var _roads := Terrain.RoadGrade.new(Terrain.TILE, {})
	var _areas: Array[Dictionary] = []
	var _regions: Dictionary[Vector2i, Array] = {}
	var _wide: Array[int] = []
	var _nearby := {}
	var _planted := {}
	var _widest := 0.0
	var _shared := false
	var _probes: PlacementProbes
	var _rng := RandomNumberGenerator.new()

	static func kind_for(id: String) -> String:
		return Catalog.PLANTS[id][0] if Catalog.PLANTS.has(id) else id

	func _init(doc: Variant, probes: PlacementProbes = null, neighbors: Dictionary = {}, paint_history := true) -> void:
		_probes = probes
		_terrain = GroundSamples.new(doc.layout, doc.terrain, doc.harbor_poses())
		# Even when terrain grading is switched off, keep all streets, paths,
		# flared junctions, canals and their sidewalks free of planting.
		_roads.build(doc.layout, [], true, 1)
		for ring: PackedVector2Array in doc.layout.ground_openings():
			_area(ring, .35)
		for row: Dictionary in doc.surfaces:
			_patch(row)
		for i in doc.objects.size():
			var obj: Dictionary = doc.objects[i]
			var pose: Transform3D = obj.pose.scaled_local(Vector3.ONE * float(obj.get("scale", 1)))
			if obj.id == Catalog.LAWN_ID:
				_patch(Catalog.lawn_row(pose))
			elif obj.id == Catalog.WATER_ID:
				var ring := PackedVector2Array()
				for v in Catalog.HarborProfile.ring():
					ring.append(Paving.xz(pose * Vector3(v.x, 0, v.y)))
				_area(ring, .6)
			else:
				_index(_obstacle(doc.catalog, obj.id, pose, doc.local_bounds("object", i)))
		for walk: Dictionary in doc.presentation.get("walkers", []):
			var path := PackedVector2Array()
			for point: Array in walk.points: path.append(Vector2(point[0], point[2]))
			_area(path, .65 + float(walk.get("lane", .35)), false)
		for edge: Dictionary in _terrain.edges:
			var path := PackedVector2Array()
			for point: Array in edge.row.points: path.append(Terrain._xz(point))
			_area(path, 1.6, false)
		# A preview needs current obstacles even after an unrelated edit,
		# but its initial tree positions already belong to the live layer.
		if not neighbors.is_empty():
			_planted = neighbors
			# Largest validated radius for an existing tree (1.25 * 2 * 1.5).
			_widest = 1.25 * 2.0 * 1.5
			_shared = true
		elif paint_history:
			replay(doc.plantings)

	func replay(rows: Array) -> void:
		# Replay has no caller waiting for the list of erased trees.
		for row: Dictionary in rows:
			_paint(row, true, false, false)

	static func _obstacle(catalog: Catalog, id: String, pose: Transform3D, box: AABB) -> Dictionary:
		var a := box.position
		var b := box.end
		var line := Paving._project(pose * PackedVector3Array([a, Vector3(b.x, 0, a.z), b, Vector3(a.x, 0, b.z)]))
		return _shape(line, 1.8 if catalog.entry(id).group == "architecture" else .35)

	static func _shape(line: PackedVector2Array, margin: float, closed := true, lawn := {}) -> Dictionary:
		var bounds := Rect2(line[0], Vector2.ZERO)
		for p in line: bounds = bounds.expand(p)
		return {"box": bounds.grow(margin + 1.5), "line": line, "margin": margin, "closed": closed, "lawn": lawn}

	func _area(line: PackedVector2Array, margin: float, closed := true, lawn := {}) -> void:
		_index(_shape(line, margin, closed, lawn))

	func _index(area: Dictionary) -> void:
		var bounds: Rect2 = area.box
		var id := _areas.size()
		_areas.append(area)
		# A long diagonal trail or a coastline can span most of the map.
		# Keep these once instead of allocating every cell of the bounding box.
		var low := Vector2i((bounds.position / REGION).floor())
		var high := Vector2i((bounds.end / REGION).floor())
		if (high.x - low.x + 1) * (high.y - low.y + 1) > MAX_REGIONS:
			_wide.append(id)
			return
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				_regions.get_or_add(Vector2i(x, z), []).append(id)

	func _tile_areas(key: Vector2i) -> Array[Dictionary]:
		var tile := Rect2(Vector2(key) * Terrain.TILE, Vector2.ONE * Terrain.TILE)
		var region := Vector2i((tile.position / REGION).floor())
		var ids: Array = _regions.get(region, [])
		if not _wide.is_empty():
			# Preserve document order while merging the two sources.
			ids = ids + _wide
			ids.sort()
		var result: Array[Dictionary] = []
		for id: int in ids:
			if tile.intersects(_areas[id].box):
				result.append(_areas[id])
		return result

	func _patch(row: Dictionary) -> void:
		_index(_patch_shape(row))

	static func _patch_shape(row: Dictionary) -> Dictionary:
		var vertices: PackedVector3Array = row.pose * row.ring
		var line := Paving._project(vertices)
		if row.id == Paving.Styles.TRAIL:
			return _shape(line, row.width * .5, false)
		elif Paving.Styles.is_lawn(row.id):
			return _shape(line, 0, true, {"vertices": vertices, "indices": row.indices})
		else:
			return _shape(line, .2)

	# Interpolate the actual paving triangles, including tilted polygon lawns.
	func _lawn_height(p: Vector2, area: Dictionary) -> float:
		var indices: PackedInt32Array = area.lawn.indices
		var vertices: PackedVector3Array = area.lawn.vertices
		var line: PackedVector2Array = area.line
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var ab := line[b] - line[a]
			var ac := line[c] - line[a]
			var d := ab.cross(ac)
			if is_zero_approx(d): continue
			var u := (p - line[a]).cross(ac) / d
			var v := ab.cross(p - line[a]) / d
			if minf(u, v) >= -.00001 and u + v <= 1.00001:
				return vertices[a].y * (1 - u - v) + vertices[b].y * u + vertices[c].y * v
		return -INF

	static func _touches(p: Vector2, line: PackedVector2Array, radius: float, closed := false) -> bool:
		if line.size() == 1: return p.distance_squared_to(line[0]) <= radius * radius
		if closed and Geometry2D.is_point_in_polygon(p, line): return true
		for i in range(0 if closed else 1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var near := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_squared_to(near) <= radius * radius: return true
		return false

	func height(p: Vector2, clearance := .0) -> float:
		if maxf(absf(p.x), absf(p.y)) > Terrain.LIMIT: return -INF
		var key := Vector2i((p / Terrain.TILE).floor())
		# RoadGrade stores the local endpoints followed by the elevation pair
		# and the two pairs of left/right half-widths at those endpoints.
		for seg: Array in _roads.by_tile.get(key, EMPTY):
			var offset: Vector2 = p - seg[0]
			var axis: Vector2 = seg[1] - seg[0]
			var t := clampf(offset.dot(axis) / maxf(.000001, axis.length_squared()), 0, 1)
			var side := 1 if axis.cross(offset) > 0 else 0
			var width := lerpf(seg[3][side], seg[4][side], t)
			if (offset - axis * t).length() <= width + clearance: return -INF
		if _probes:
			_probes.record(key, p, clearance)
		if not _nearby.has(key):
			_nearby[key] = _tile_areas(key)
		var lawn := -INF
		for area: Dictionary in _nearby[key]:
			if not area.box.has_point(p): continue
			if not area.lawn.is_empty():
				lawn = maxf(lawn, _lawn_height(p, area))
			elif _touches(p, area.line, area.margin + clearance, area.closed):
				return -INF
		return maxf(_terrain.height_at(p.x, p.y) + Ground.LEVEL, lawn)

	func paint(row: Dictionary, commit := true) -> Array[Dictionary]:
		# Normal previews only read the live layer. Detach before an edit.
		if _shared and commit:
			_planted = _planted.duplicate(true)
			_shared = false
		return _paint(row, commit, false)

	# Previous brush previews can still inspect their old cells. Tree
	# records never change here, so copy only the lists we write to.
	func append_stroke(row: Dictionary, probes: PlacementProbes) -> Dictionary:
		_planted = _planted.duplicate()
		_shared = false
		_probes = probes
		_paint(row, true, true, false)
		_probes = null
		var groups := tiles()
		_shared = true
		return groups

	func _paint(row: Dictionary, commit: bool, copy_cells: bool, ordered_erase := true) -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		if row.get("erase", false):
			var line := PackedVector2Array()
			for pair: Array in row.points: line.append(Terrain._xz(pair))
			if line.is_empty():
				return result
			# Keep the original iteration order. Include edge cells on both
			# sides of the brush before doing exact distance tests.
			var bounds := Rect2(line[0], Vector2.ZERO)
			for p in line:
				bounds = bounds.expand(p)
			bounds = bounds.grow(row.radius)
			var low := Vector2i((bounds.position / CELL).floor()) - Vector2i.ONE
			var high := Vector2i((bounds.end / CELL).floor()) + Vector2i.ONE
			# Public previews return erasures in the original insertion order.
			# Replaying history only needs the surviving cells, in order.
			var cells := []
			if ordered_erase or (high.x - low.x + 1) * (high.y - low.y + 1) >= _planted.size():
				for key: Vector2i in _planted:
					if key.x >= low.x and key.x <= high.x and key.y >= low.y and key.y <= high.y:
						cells.append(key)
			else:
				for x in range(low.x, high.x + 1):
					for z in range(low.y, high.y + 1):
						var key := Vector2i(x, z)
						if _planted.has(key):
							cells.append(key)
			for key: Vector2i in cells:
				var cell: Array = _planted[key]
				var detach := copy_cells
				for i in range(cell.size() - 1, -1, -1):
					if _touches(Paving.xz(cell[i].position), line, row.radius):
						result.append(cell[i].duplicate() if _shared else cell[i])
						if commit:
							if detach:
								cell = cell.duplicate()
								_planted[key] = cell
								detach = false
							cell.remove_at(i)
				if commit and cell.is_empty(): _planted.erase(key)
			return result
		# A replay can insert directly in sample order. Preview and live
		# copy-on-write edits still need a separate list of new neighbours.
		var direct := commit and not copy_cells
		var staged := _planted if direct else {}
		var neighbors := [_planted] if direct else [staged, _planted]
		var seed_value := int(row.get("seed", 1))
		var species: Array = row.species
		var variation: float = row.get("variation", .18)
		var size := float(row.get("scale", 1))
		for p in _samples(row):
			# Hash a location independently of its neighbours. Blocking a tree
			# with a new building never rerolls the rest of the grove.
			_rng.seed = hash([seed_value, p])
			var id: String = species[_rng.randi_range(0, species.size() - 1)]
			var kind := kind_for(id)
			var variant := _rng.randi_range(0, Street.PLANT_VARIANT_COUNT - 1)
			if RESTRICT_VARIANTS.has(id):
				var choices: Array = RESTRICT_VARIANTS[id]
				variant = choices[variant % choices.size()]
			var scale := size * (1 + _rng.randf_range(-variation, variation))
			var space := float(SPACE.get(kind, 1.25)) * scale
			var key := Vector2i((p / CELL).floor())
			if _crowded(p, space, neighbors): continue
			var y := height(p, clampf(space * .67, .22, 1.5))
			if not is_finite(y): continue
			# Sink the foot into the slope without tilting trunks with the hill.
			var reach := minf(.32, space * .4)
			var low := y
			for axis: Vector2 in SLOPE_AXES:
				low = minf(low, height(p + axis * reach))
			if y - low > reach: continue
			if kind in ["agave", "shrub"]: low -= .04 * scale
			var plant := {"kind": kind, "variant": variant, "rotation": _rng.randf_range(0, TAU),
					"position": Vector3(p.x, low, p.y), "scale": scale, "space": space}
			_widest = maxf(_widest, space)
			if not staged.has(key): staged[key] = []
			staged[key].append(plant)
			result.append(plant)
		if copy_cells:
			for key: Vector2i in staged:
				if not _planted.has(key): _planted[key] = []
				else: _planted[key] = _planted[key].duplicate()
				_planted[key].append_array(staged[key])
		return result

	func _crowded(p: Vector2, space: float, neighbors: Array) -> bool:
		# Shrink the search only. The original distance still decides
		# acceptance. A millimetre guard covers float rounding on a cell edge.
		var limit := _widest + space + .001
		var x0 := floori((p.x - limit) / CELL)
		var x1 := floori((p.x + limit) / CELL)
		for z in range(floori((p.y - limit) / CELL), floori((p.y + limit) / CELL) + 1):
			for x in range(x0, x1 + 1):
				var cell := Vector2i(x, z)
				for index: Dictionary in neighbors:
					for tree: Dictionary in index.get(cell, EMPTY):
						var at: Vector3 = tree.position
						if p.distance_to(Vector2(at.x, at.z)) < space + tree.space: return true
		return false

	# Sample a jittered lattice in the swept disk, or march at equal intervals
	# along the polyline. A click always has a candidate exactly at its centre.
	func _samples(row: Dictionary) -> PackedVector2Array:
		var origin := Terrain._xz(row.points[0])
		var out := PackedVector2Array([origin])
		var step: float = row.spacing
		if row.get("pattern") == "row":
			var distance := step
			for i in range(1, row.points.size()):
				var a := Terrain._xz(row.points[i - 1])
				var b := Terrain._xz(row.points[i])
				var length := a.distance_to(b)
				while distance <= length:
					out.append(a.move_toward(b, distance))
					distance += step
				distance -= length
			return out
		var seed_value := int(row.get("seed", 1))
		_rng.seed = hash([seed_value, origin])
		var yaw := _rng.randf_range(-PI, PI)
		var radius := float(row.radius) / step
		var margin := Vector2.ONE * (radius + .4)
		var seen := {Vector2i.ZERO: true}
		var a := Vector2.ZERO
		for pair: Array in row.points:
			var b := (Terrain._xz(pair) - origin).rotated(-yaw) / step
			# Short segments bound work on long diagonal drags.
			var n := maxi(1, ceili(a.distance_to(b) / maxf(4, radius * 2)))
			for j in n:
				var start := a.lerp(b, float(j) / n)
				var end := a.lerp(b, float(j + 1) / n)
				var lo := Vector2i((start.min(end) - margin).ceil())
				var hi := Vector2i((start.max(end) + margin).floor())
				for z in range(lo.y, hi.y + 1):
					for x in range(lo.x, hi.x + 1):
						var key := Vector2i(x, z)
						if seen.has(key): continue
						_rng.seed = hash(Vector3i(x, z, seed_value))
						var p := Vector2(key) + Vector2(_rng.randf_range(-.34, .34), _rng.randf_range(-.34, .34))
						var near := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
						if p.distance_to(near) > radius: continue
						seen[key] = true
						out.append(origin + p.rotated(yaw) * step)
			a = b
		return out

	func tiles() -> Dictionary:
		var grouped := {}
		for cell: Array in _planted.values():
			# The eight-metre cells align exactly with the 160-metre tiles.
			if cell.is_empty(): continue
			var key := Vector2i((Paving.xz(cell[0].position) / TILE).floor())
			if not grouped.has(key): grouped[key] = []
			var rows: Array = grouped[key]
			if _shared:
				for tree: Dictionary in cell:
					rows.append(tree.duplicate())
			else:
				rows.append_array(cell)
		return grouped


## Record every test against objects, including rejected seeds and slope
## probes. If their answers don't change, no first seed can change, so the
## sequence of neighbour checks and erasures is identical as well.
class PlacementProbes:
	# The complete island uses about 940k slope and obstacle samples.
	const LIMIT := 1 << 20

	# One chain per cell, stored as first/last offsets. Preserve the
	# original order without a script instance and two arrays per cell.
	var _cells: Dictionary[Vector2i, Vector2i] = {}
	var _points := PackedVector2Array()
	var _clearance := PackedFloat64Array()
	var _next := PackedInt32Array()
	var _count := 0

	func record(key: Vector2i, p: Vector2, clearance: float) -> void:
		if _count > LIMIT:
			return
		_count += 1
		if _count > LIMIT:
			_cells.clear()
			_points.clear()
			_clearance.clear()
			_next.clear()
			return
		var slot := _points.size()
		var span: Vector2i = _cells.get(key, Vector2i(slot, -1))
		if span.y >= 0:
			_next[span.y] = slot
		_cells[key] = Vector2i(span.x, slot)
		_points.append(p)
		_clearance.append(clearance)
		_next.append(-1)

	func _differs(area: Dictionary, other: Dictionary) -> bool:
		if area.is_empty():
			return false
		var box: Rect2 = area.box
		var low := Vector2i((box.position / Terrain.TILE).floor())
		var high := Vector2i((box.end / Terrain.TILE).floor())
		if (high.x - low.x + 1) * (high.y - low.y + 1) > Site.MAX_REGIONS:
			return true
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				var key := Vector2i(x, z)
				if not _cells.has(key):
					continue
				var tile := Rect2(Vector2(key) * Terrain.TILE, Vector2.ONE * Terrain.TILE)
				if not tile.intersects(box):
					continue
				var compare := not other.is_empty() and tile.intersects(other.box)
				var slot := _cells[key].x
				while slot >= 0:
					var i := slot
					slot = _next[i]
					var p := _points[i]
					if not box.has_point(p):
						continue
					# Moving a lawn can change the height of a root or a slope sample.
					if not area.lawn.is_empty():
						return true
					if not Site._touches(p, area.line, area.margin + _clearance[i], area.closed):
						continue
					if not compare or not other.box.has_point(p) or not Site._touches(
							p, other.line, other.margin + _clearance[i], other.closed):
						return true
		return false

	func unchanged(doc: Variant, edit: Dictionary) -> bool:
		if _count > LIMIT or edit.kind not in ["object", "surface"]:
			return false
		var areas: Array[Dictionary] = []
		for obj: Dictionary in [edit.before, edit.after]:
			if obj.is_empty():
				areas.append({})
				continue
			if edit.kind == "surface":
				areas.append(Site._patch_shape(obj))
				continue
			# Water changes grading. A lawn changes the height under the roots.
			if obj.id in [Catalog.WATER_ID, Catalog.LAWN_ID]:
				return false
			var pose: Transform3D = obj.pose.scaled_local(Vector3.ONE * float(obj.get("scale", 1)))
			var node: Node3D
			if edit.index < doc.objects.size() and is_same(doc.objects[edit.index], obj):
				node = doc.node_for("object", edit.index)
			areas.append(Site._obstacle(doc.catalog, obj.id, pose, doc.catalog.bounds(obj.id, node)))
		# Changing only the finish keeps exactly the same exclusion or height field.
		if areas[0] == areas[1]:
			return true
		return not _differs(areas[0], areas[1]) and not _differs(areas[1], areas[0])


func matches_strokes(rows: Array[Dictionary]) -> bool:
	return not _strokes.is_empty() and rows == _strokes


func apply_edit(doc: Variant, edit: Dictionary, forward: bool, checked_append := false) -> bool:
	var site: Site = _brush.get_ref() if _brush else null
	_brush = null
	if edit.kind != "plantings":
		return can_keep_groves(doc, edit)
	# An appended stroke reads the complete result of the previous strokes.
	# Compare the values too, since the document exposes mutable dictionaries.
	if not forward or _strokes.is_empty() or _neighbors.is_empty() or not _probes or _probes._count > PlacementProbes.LIMIT \
			or doc.plantings.size() != _strokes.size() + 1 or edit.before.size() != _strokes.size():
		return false
	if not checked_append:
		for i in _strokes.size():
			if doc.plantings[i] != _strokes[i]:
				return false
	if not site or not site._shared or not is_same(site._planted, _neighbors):
		site = Site.new(doc, null, _neighbors)
	var stroke: Dictionary = doc.plantings[-1]
	var groups := site.append_stroke(stroke, _probes)
	_neighbors = site._planted if _probes._count <= PlacementProbes.LIMIT else {}
	if _neighbors.is_empty():
		_strokes.clear()
	else:
		_strokes.append(stroke.duplicate(true))
		_brush = weakref(site)
	_refresh_tiles(groups, _large_plan)
	return true


func can_keep_groves(doc: Variant, edit: Dictionary) -> bool:
	return _probes != null and _probes.unchanged(doc, edit)


func preview_site(doc: Variant, active := false) -> Site:
	var site := Site.new(doc, null, _neighbors)
	if active:
		# Only the open brush owns the terrain and obstacle index.
		_brush = weakref(site)
	return site


func owns_brush(site: Site) -> bool:
	return site and _brush and _brush.get_ref() == site


## Play starts from the same brushes and obstacles as the suspended editor.
## Clone the nodes for the second physics space, sharing only finished mesh
## buffers, shape resources and read-only placement rows. The new camera has
## its own horizon range and no reference to the editor's brush probes.
func play_copy():
	var copy := new()
	copy._large_plan = _large_plan
	copy.count = count
	for key: Vector2i in _tiles:
		var source: Node3D = _tiles[key].node
		var tile := source.duplicate(0) as Node3D
		var horizon := tile.get_node_or_null(^"HorizonCanopy") as GeometryInstance3D
		if horizon:
			horizon.visibility_range_end = HorizonCanopy.watch(copy).far
		copy.add_child(tile)
		copy._tiles[key] = {"node": tile, "rows": _tiles[key].rows}
	return copy


func refresh(doc: Variant, exporting := false) -> void:
	_brush = null
	_probes = PlacementProbes.new() if not exporting and is_instance_valid(doc.preview_ground) else null
	var site := Site.new(doc, _probes)
	var groups := site.tiles()
	_neighbors = site._planted if _probes and _probes._count <= PlacementProbes.LIMIT else {}
	site = null
	_strokes.clear()
	# A stage can also bind to records filled by direct dictionary writes.
	if not _neighbors.is_empty() and doc.plantings.all(validate):
		_strokes = doc.plantings.duplicate(true)
	_refresh_tiles(groups, not exporting and doc.layout.pieces.size() >= Street.LARGE_PLAN)


func _refresh_tiles(groups: Dictionary, large: bool) -> void:
	if large != _large_plan:
		_templates.clear()
	count = 0
	for key: Vector2i in _tiles.keys():
		if large != _large_plan or groups.get(key) != _tiles[key].rows:
			_tiles[key].node.free()
			_tiles.erase(key)
	_large_plan = large
	for key: Vector2i in groups:
		var rows: Array = groups[key]
		count += rows.size()
		if _tiles.has(key):
			# The batch is unchanged. Share the new placement records with
			# the brush instead of retaining a second identical copy.
			_tiles[key].rows = rows
			continue
		var tile := Node3D.new()
		tile.name = "Grove_%d_%d" % [key.x, key.y]
		Street.build_game(tile, rows, _templates, large)
		if large:
			HorizonCanopy.add_to(tile, rows, _templates, self)
		_trunks(tile, rows)
		add_child(tile)
		_tiles[key] = {"node": tile, "rows": rows}


## The game retains the ordered placements only. Omit brush-only metadata
## and keep rotations and sizes at the same precision as the original rows.
class Batch:
	var points := PackedVector3Array()
	var turns := PackedFloat64Array()
	var sizes := PackedFloat64Array()
	var styles := PackedByteArray()
	var reach := 0.0

	func add(row: Dictionary) -> void:
		points.append(row.position)
		turns.append(row.rotation)
		sizes.append(row.scale)
		styles.append(Street.PLANTS.find(row.kind) * Street.PLANT_VARIANT_COUNT + row.variant)
		reach = maxf(reach, Street.GAME_PLANT_RANGES[row.kind])

	func kind(i: int) -> String:
		@warning_ignore("integer_division")
		return Street.PLANTS[styles[i] / Street.PLANT_VARIANT_COUNT]

	func rows() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for i in points.size():
			result.append({"position": points[i], "kind": kind(i), "rotation": turns[i],
					"scale": sizes[i], "variant": styles[i] % Street.PLANT_VARIANT_COUNT})
		return result


class PlantTile:
	var trees := Batch.new()
	var low := Batch.new()

	func _init(rows: Array) -> void:
		for row: Dictionary in rows:
			if Street.is_canopy(row.kind):
				trees.add(row)
			else:
				low.add(row)


## Keep one verified result per project, never a serialised Variant or scene.
## The file contains a digest, then signed tile coordinates, two counts and
## raw arrays (three float32, two float64 and one style byte per plant).
class Replay:
	const CACHE := "res://.godot/luma-bay-plantings-v1.bin"
	const PREVIEW_CACHE := "res://.godot/luma-bay-plantings-preview-v1.bin"
	const LIMIT := 16 * 1024 * 1024
	const HEADER := 32
	var tiles: Dictionary[Vector2i, PlantTile] = {}

	# Opening a district or running a partial route test must not evict
	# the launcher’s whole island. Keep at most one snapshot per mode.
	static func location(options: PackedStringArray) -> String:
		return CACHE if "--devtool-play-island" in options else PREVIEW_CACHE

	# Both the editor executable and the local release template can run
	# project.godot directly. Packaged games have a binary project instead.
	static func available() -> bool:
		if Engine.is_editor_hint() or OS.has_feature("double") or OS.has_feature("web"):
			return false
		var project := ProjectSettings.globalize_path("res://project.godot")
		return project.is_absolute_path() and FileAccess.file_exists(project) \
				and FileAccess.file_exists("res://project.godot") and not FileAccess.file_exists("res://project.binary") \
				and DirAccess.dir_exists_absolute("res://.godot")

	static func signature(doc: Variant, site: Site, layer_script: GDScript) -> PackedByteArray:
		var context := HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		# Include the sources actually loaded by this game.
		var scripts := [layer_script, Terrain, Terrain.RoadGrade, Ground, Catalog, Street, Paving]
		var terrain_script: GDScript = Terrain
		var island: GDScript = terrain_script.get_script_constant_map().get("Island")
		if island:
			scripts.append(island)
		for script: GDScript in scripts:
			if not script or script.source_code.is_empty():
				return PackedByteArray()
			context.update(script.source_code.sha256_buffer())
		for data: Variant in [Engine.get_version_info(), Street.PLANTS, Catalog.PLANTS, doc.plantings,
				doc.terrain, site._areas, site._roads.by_tile, site._terrain.roads.by_tile]:
			var bytes := var_to_bytes(data)
			if bytes.is_empty():
				return PackedByteArray()
			context.update(bytes)
		return context.finish()

	static func checksum(inputs: PackedByteArray, raw: PackedByteArray) -> PackedByteArray:
		var context := HashingContext.new()
		context.start(HashingContext.HASH_SHA256)
		context.update(inputs)
		context.update(raw)
		return context.finish()

	func capture(groups: Dictionary) -> void:
		for key: Vector2i in groups:
			tiles[key] = PlantTile.new(groups[key])

	func encode() -> PackedByteArray:
		var raw := PackedByteArray()
		for key in tiles:
			var tile := tiles[key]
			if raw.size() + 16 + 29 * (tile.trees.points.size() + tile.low.points.size()) > LIMIT - HEADER:
				return PackedByteArray()
			raw.append_array(PackedInt32Array([key.x, key.y, tile.trees.points.size(), tile.low.points.size()]).to_byte_array())
			for batch: Batch in [tile.trees, tile.low]:
				raw.append_array(batch.points.to_byte_array())
				raw.append_array(batch.turns.to_byte_array())
				raw.append_array(batch.sizes.to_byte_array())
				raw.append_array(batch.styles)
		return raw

	func decode(raw: PackedByteArray) -> bool:
		var offset := 0
		while offset < raw.size():
			if raw.size() - offset < 16:
				return false
			var key := Vector2i(raw.decode_s32(offset), raw.decode_s32(offset + 4))
			var trees := raw.decode_u32(offset + 8)
			var low := raw.decode_u32(offset + 12)
			offset += 16
			if tiles.has(key) or trees + low < 1 or 29 * (trees + low) > raw.size() - offset:
				return false
			var tile := PlantTile.new([])
			for batch: Batch in [tile.trees, tile.low]:
				var n := trees if batch == tile.trees else low
				if n == 0:
					continue
				var xyz := raw.slice(offset, offset + n * 12).to_float32_array()
				batch.turns = raw.slice(offset + n * 12, offset + n * 20).to_float64_array()
				batch.sizes = raw.slice(offset + n * 20, offset + n * 28).to_float64_array()
				batch.styles = raw.slice(offset + n * 28, offset + n * 29)
				offset += n * 29
				batch.points.resize(n)
				for i in n:
					var at := Vector3(xyz[3*i], xyz[3*i+1], xyz[3*i+2])
					if not at.is_finite() or absf(at.x) > Terrain.LIMIT \
							or absf(at.z) > Terrain.LIMIT or absf(at.y) > Terrain.LIMIT \
							or Vector2i((Vector2(at.x, at.z) / TILE).floor()) != key \
							or not Terrain._number(batch.turns[i], 0., TAU + .00001) \
							or not Terrain._number(batch.sizes[i], .125, 3.) \
							or batch.styles[i] >= Street.PLANTS.size() * Street.PLANT_VARIANT_COUNT:
						return false
					var kind := batch.kind(i)
					if Street.is_canopy(kind) != (batch == tile.trees):
						return false
					batch.points[i] = at
					batch.reach = maxf(batch.reach, Street.GAME_PLANT_RANGES[kind])
			tiles[key] = tile
		return not tiles.is_empty()

	func restore(file: FileAccess, inputs: PackedByteArray) -> bool:
		var length := file.get_length()
		if length <= HEADER or length > LIMIT:
			return false
		var header := file.get_buffer(HEADER)
		var data := file.get_buffer(length - HEADER)
		if data.size() != length - HEADER or checksum(inputs, data) != header:
			return false
		if decode(data):
			return true
		tiles.clear()
		return false

	func write(file: FileAccess, inputs: PackedByteArray) -> bool:
		var data := encode()
		if data.is_empty():
			return false
		file.store_buffer(checksum(inputs, data))
		file.store_buffer(data)
		file.flush()
		return file.get_error() == OK and file.get_position() == HEADER + data.size()


func _placements(doc: Variant, preview: Variant) -> Replay:
	var result := Replay.new()
	if preview and preview._large_plan:
		for key: Vector2i in preview._tiles:
			result.tiles[key] = PlantTile.new(preview._tiles[key].rows)
		return result
	var site := Site.new(doc, null, {}, false)
	var path := Replay.location(OS.get_cmdline_user_args())
	var inputs := PackedByteArray()
	if doc.plantings.size() >= 512 and doc.layout.pieces.size() >= Street.LARGE_PLAN \
			and not doc.preview_ground and Replay.available():
		inputs = Replay.signature(doc, site, get_script())
		if not inputs.is_empty() and FileAccess.file_exists(path):
			var file := FileAccess.open(path, FileAccess.READ)
			if file:
				var restored := result.restore(file, inputs)
				file.close()
				if restored:
					return result
	site.replay(doc.plantings)
	result.capture(site.tiles())
	if inputs.is_empty():
		return result
	# A cache hit needs no write access. Publish a miss only after a
	# complete write, even if another instance is starting at the same time.
	var temporary := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var output := FileAccess.open(temporary, FileAccess.WRITE)
	if output:
		var saved := result.write(output, inputs)
		output.close()
		if not saved or DirAccess.rename_absolute(temporary, path) != OK:
			DirAccess.remove_absolute(temporary)
	return result


class LiveGrove:
	var data: PlantTile
	var key: Vector2i
	var bounds: AABB
	var tile: Node3D
	var horizon: MeshInstance3D
	var detail: Node3D
	var low: Node3D
	var source: MeshInstance3D


var _groves: Array[LiveGrove] = []
var _stream_eye := Vector3.INF
var _stream_focus := Vector3.INF
var _stream_far := 0.
var _prefetch: Array[Callable] = []


func prepare_stream(doc: Variant, preview_layer: Variant = null) -> void:
	var replay := _placements(doc, preview_layer)
	_large_plan = true
	if preview_layer and preview_layer._large_plan:
		_templates = preview_layer._templates.duplicate()
	for key in replay.tiles:
		var grove := LiveGrove.new()
		grove.key = key
		grove.data = replay.tiles[key]
		var trees := grove.data.trees
		count += trees.points.size() + grove.data.low.points.size()
		var floor_y := INF
		var top_y := -INF
		for batch: Batch in [trees, grove.data.low]:
			for point in batch.points:
				floor_y = minf(floor_y, point.y)
				top_y = maxf(top_y, point.y)
		# Include the highest crowns even on a steep hillside. A camera
		# directly overhead can still be kilometres above the undergrowth.
		grove.bounds = AABB(Vector3(key.x * TILE, floor_y, key.y * TILE),
				Vector3(TILE, top_y - floor_y + 96., TILE))
		if not trees.points.is_empty():
			if preview_layer and preview_layer._large_plan:
				grove.source = preview_layer._tiles[key].node.get_node_or_null(^"HorizonCanopy")
			var body := StaticBody3D.new()
			body.name = "Grove_%d_%d" % [key.x, key.y]
			body.set_meta(&"planting_trunks", true)
			body.collision_mask = 0
			for i in trees.points.size():
				var kind := trees.kind(i)
				var variant := trees.styles[i] % Street.PLANT_VARIANT_COUNT
				var model_key := "%s_%d" % [kind, variant]
				if not _templates.has(model_key):
					_templates[model_key] = {"mesh": Street._large_plant(kind, variant)}
				var shape := _trunk_shape(_templates[model_key], kind)
				var size := trees.sizes[i]
				var at := trees.points[i] + Vector3.UP * shape.height * size * .5
				var owner_id := body.create_shape_owner(body)
				body.shape_owner_set_transform(owner_id, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))
				body.shape_owner_add_shape(owner_id, shape)
			add_child(body)
			grove.tile = body
		_groves.append(grove)


func _detail(batch: Batch, key: Vector2i, title: String) -> Node3D:
	var node := Node3D.new()
	node.name = "%s_%d_%d" % [title, key.x, key.y]
	Street.build_game(node, batch.rows(), _templates, true)
	add_child(node)
	return node


func _show_horizon(grove: LiveGrove) -> void:
	if is_instance_valid(grove.source):
		grove.horizon = grove.source.duplicate(0)
		grove.horizon.visibility_range_end = HorizonCanopy.watch(self).far
		grove.tile.add_child(grove.horizon)
	else:
		grove.horizon = HorizonCanopy.add_to(grove.tile, grove.data.trees.rows(), _templates, self)


func _show_detail(grove: LiveGrove, trees: bool) -> void:
	if trees:
		grove.detail = _detail(grove.data.trees, grove.key, "Trees")
	else:
		grove.low = _detail(grove.data.low, grove.key, "Groundcover")


func _request(job: Callable, spare: float) -> void:
	# The visible band plus camera travel, mesh extents and visibility
	# margins is always synchronous. Spread only the outer strip over ticks.
	if spare <= 80.:
		job.call()
	else:
		_prefetch.append(job)


func stream_at(camera_world: Vector3, focus_world: Vector3, immediate := false) -> void:
	if _groves.is_empty():
		return
	var eye := to_local(camera_world)
	var focus := to_local(focus_world)
	var far := HorizonCanopy.PANORAMA if camera_world.y > 320. or (
			_stream_far == HorizonCanopy.PANORAMA and camera_world.y >= 240.) else HorizonCanopy.RANGE
	if not immediate and _stream_far == far and _stream_eye.distance_squared_to(eye) < 24.*24. \
			and _stream_focus.distance_squared_to(focus) < 24.*24.:
		if not _prefetch.is_empty():
			_prefetch.pop_back().call()
		return
	_prefetch.clear()
	_stream_eye = eye
	_stream_focus = focus
	_stream_far = far
	for grove in _groves:
		var camera_range := eye.distance_to(eye.clamp(grove.bounds.position, grove.bounds.end))
		var near := minf(camera_range, focus.distance_to(focus.clamp(grove.bounds.position, grove.bounds.end)))
		if grove.tile:
			if not grove.horizon and camera_range <= far + 144.:
				_request(_show_horizon.bind(grove), camera_range - far)
			elif grove.horizon and camera_range > far + 256.:
				grove.horizon.free()
				grove.horizon = null
			if not grove.detail and near <= grove.data.trees.reach + 144.:
				_request(_show_detail.bind(grove, true), near - grove.data.trees.reach)
			elif grove.detail and near > grove.data.trees.reach + 224.:
				grove.detail.free()
				grove.detail = null
		if not grove.data.low.points.is_empty():
			if not grove.low and near <= grove.data.low.reach + 144.:
				_request(_show_detail.bind(grove, false), near - grove.data.low.reach)
			elif grove.low and near > grove.data.low.reach + 224.:
				grove.low.free()
				grove.low = null


static func _trunk_shape(model: Dictionary, kind: String) -> CylinderShape3D:
	if not model.has("trunk"):
		var trunk := CylinderShape3D.new()
		trunk.height = model.mesh.get_aabb().size.y * .64
		trunk.radius = Street.trunk_radius(kind)
		model.trunk = trunk
	return model.trunk


func _trunks(tile: Node3D, rows: Array) -> void:
	var body: StaticBody3D
	for tree: Dictionary in rows:
		if not Street.is_canopy(tree.kind): continue
		if not body:
			body = StaticBody3D.new()
			body.name = "Trunks"
			body.set_meta(&"planting_trunks", true)
			body.collision_mask = 0
			tile.add_child(body)
		var model: Dictionary = _templates["%s_%d" % [tree.kind, tree.variant]]
		var trunk := _trunk_shape(model, tree.kind)
		var collider := CollisionShape3D.new()
		collider.name = "Trunk_%d" % body.get_child_count()
		collider.shape = trunk
		collider.scale = Vector3.ONE * tree.scale
		collider.position = tree.position + Vector3.UP * trunk.height * tree.scale * .5
		body.add_child(collider)


static func export_plantings(root: Node3D, doc: Variant) -> void:
	var generated := new()
	generated.refresh(doc, true)
	var baked := Node3D.new()
	baked.name = "Plantings"
	root.add_child(baked)
	baked.owner = root
	for tile in generated.get_children():
		generated.remove_child(tile)
		baked.add_child(tile)
	generated.free()
	Catalog.assign_owners(baked, root)

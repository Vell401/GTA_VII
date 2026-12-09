extends Node3D

const Streets := preload("res://scripts/streetscape/streetscape_builder.gd")
const Marina := preload("res://assets/streetscape/marina_streetlamp.glb")
const TunnelStrip := preload("res://assets/roads/lighting/tunnel_strip.tscn")
const CoastalLighting := preload("res://scripts/world/coastal_lighting.gd")
const Lightmap := preload("res://scripts/roads/kit_lightmap.gd")
const NETWORKS := &"road_kit_network"
const CELL := 24.0
const MARINA_MAST_Z := .47
const WALK_LEVEL := .15

## The host city or workshop supplies its own evening switch. This setting is
## used when the exported network is placed in a world without CoastalLighting.
@export var standalone_evening := false:
	set(value):
		standalone_evening = value
		if is_inside_tree():
			_notify_networks()

var _standalone: CoastalLighting
var _boulevard_mesh: Mesh
var _mast_shape: CylinderShape3D
var _lightmap := Lightmap.new()


func _enter_tree() -> void:
	add_to_group(NETWORKS)


func _ready() -> void:
	_notify_networks()


func _exit_tree() -> void:
	_lightmap.clear()
	_notify_networks()


func _notify_networks() -> void:
	get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED | SceneTree.GROUP_CALL_UNIQUE,
			NETWORKS, &"_sync_standalone")


func _sync_standalone() -> void:
	if not is_inside_tree():
		return
	var world := get_world_3d()
	var primary: Node3D
	var dusk := "--evening" in OS.get_cmdline_user_args()
	for host: Node3D in get_tree().get_nodes_in_group(&"coastal_light_host"):
		if host.get_world_3d() == world:
			primary = host
			dusk = host.evening
			break
	if not primary:
		for network: Node3D in get_tree().get_nodes_in_group(NETWORKS):
			if network.get_world_3d() == world:
				if not primary:
					primary = network
				dusk = dusk or network.standalone_evening
	if primary == self:
		if not _standalone:
			_standalone = CoastalLighting.new()
			_standalone.road_lamps_only = true
			_standalone.evening = dusk
			add_child(_standalone)
		elif _standalone.evening != dusk:
			_standalone.set_evening(dusk)
	elif _standalone:
		remove_child(_standalone)
		_standalone.queue_free()
		_standalone = null
	_lightmap.display(self, dusk)


## All geometry and light markers are ordinary scene nodes. Giving the export
## root as scene_owner preserves the external Marina instances and custom poles.
static func rebuild(parent: Node3D, pieces: Array, routes_for: Callable, scene_owner: Node = null) -> void:
	var network = parent.get_node_or_null("RoadLighting")
	if pieces.is_empty():
		if network:
			network._lightmap.clear()
			parent.remove_child(network)
			network.free()
		return
	if not network:
		network = new()
		network.name = "RoadLighting"
		parent.add_child(network)
		network.owner = scene_owner
	network._lightmap.clear()
	var previous: Node = network.get_node_or_null("Fixtures")
	if previous:
		network.remove_child(previous)
		previous.free()
	var fixtures := Node3D.new()
	fixtures.name = "Fixtures"
	network.add_child(fixtures)
	fixtures.owner = scene_owner
	network._populate(fixtures, pieces, routes_for, scene_owner)
	if network.is_inside_tree():
		network._sync_standalone.call_deferred()


static func _vector(value: Variant) -> Vector3:
	if value is Vector3:
		return value
	return Vector3(value[0], value[1], value[2])


func _populate(fixtures: Node3D, pieces: Array, routes_for: Callable, scene_owner: Node) -> void:
	var routes: Array[Dictionary] = []
	var sockets := {}
	var surfaces := {}
	var planted := {}
	for index in pieces.size():
		var piece: Dictionary = pieces[index]
		var pose: Transform3D = piece.pose
		for spec: Dictionary in routes_for.call(piece):
			var kind: String = spec.kind
			var points := PackedVector3Array()
			var along := PackedFloat32Array()
			var widths := PackedFloat32Array()
			for i in spec.points.size():
				var point := pose * _vector(spec.points[i])
				if not points.is_empty() and points[-1].distance_squared_to(point) < .000001:
					continue
				along.append(0.0 if points.is_empty() else along[-1] + points[-1].distance_to(point))
				widths.append(float(spec.widths[i]) if spec.has("widths") else float(spec.half_width))
				points.append(point)
			if points.size() < 2:
				continue
			var family := 0
			if kind == "path" or kind == "park":
				family = 1
			elif kind == "tunnel":
				family = 2
			var route := {"points": points, "along": along, "widths": widths, "kind": kind,
					"piece": index, "family": family, "side": int(spec.get("side", 0)),
					"ceiling": float(spec.get("ceiling", 5.4))}
			_index_surface(route, surfaces)
			if family == 2 and not spec.get("lights", []).is_empty():
				for light: Dictionary in spec.lights:
					var marker := _marker(fixtures, pose * _vector(light.at), pose.basis * _vector(light.beam),
							"tunnel", scene_owner)
					marker.set_meta(&"road_piece", index)
				continue
			for end in 2:
				var point := Vector3i((points[0 if end == 0 else -1] * 16.0).round())
				var key := Vector4i(point.x, point.y, point.z, family)
				sockets.get_or_add(key, []).append(routes.size() * 2 + end)
			routes.append(route)

	# Only a pair of meeting ends continues a run. At a junction each branch
	# gets its own spacing; short constituent modules share a single stationing.
	var links := PackedInt32Array()
	links.resize(routes.size() * 2)
	links.fill(-1)
	for pair: Array in sockets.values():
		if pair.size() == 2:
			links[pair[0]] = pair[1]
			links[pair[1]] = pair[0]
	var visited := {}
	for end in links.size():
		if links[end] < 0 and not visited.has(end >> 1):
			_light_run(end, links, visited, routes, surfaces, planted, fixtures, scene_owner)
	for index in routes.size():
		if not visited.has(index):
			_light_run(index * 2, links, visited, routes, surfaces, planted, fixtures, scene_owner)


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


static func _index_surface(route: Dictionary, cells: Dictionary) -> void:
	var points: PackedVector3Array = route.points
	var widths: PackedFloat32Array = route.widths
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var margin := Vector3.ONE * (maxf(widths[i - 1], widths[i]) + .45)
		var lo := _cell(a.min(b) - margin)
		var hi := _cell(a.max(b) + margin)
		var segment := {"a": a, "b": b, "w0": widths[i - 1], "w1": widths[i], "family": route.family}
		for x in range(lo.x, hi.x + 1):
			for z in range(lo.y, hi.y + 1):
				cells.get_or_add(Vector2i(x, z), []).append(segment)


func _light_run(entry: int, links: PackedInt32Array, visited: Dictionary, routes: Array[Dictionary],
		surfaces: Dictionary, planted: Dictionary, fixtures: Node3D, scene_owner: Node) -> void:
	var run := PackedInt32Array()
	var ends := PackedFloat32Array()
	var length := 0.0
	var family: int = routes[entry >> 1].family
	while entry >= 0 and not visited.has(entry >> 1):
		visited[entry >> 1] = true
		run.append(entry)
		length += routes[entry >> 1].along[-1]
		ends.append(length)
		entry = links[entry ^ 1]
	var spacing := 16.0 if family != 2 else 11.0
	var count := maxi(1, roundi(length / spacing))
	var step := length / count
	for i in count:
		for offset: float in [0.0, -.26, .26]:
			var station := (i + .5 + offset) * step
			var part := mini(ends.bsearch(station), ends.size() - 1)
			var socket := run[part]
			var route := routes[socket >> 1]
			var s := station - (0.0 if part == 0 else ends[part - 1])
			var reverse := (socket & 1) != 0
			if reverse:
				s = route.along[-1] - s
			var along: PackedFloat32Array = route.along
			var points: PackedVector3Array = route.points
			var segment := clampi(along.bsearch(s), 1, along.size() - 1)
			var t := inverse_lerp(along[segment - 1], along[segment], s)
			var at := points[segment - 1].lerp(points[segment], t)
			var chord := points[segment] - points[segment - 1]
			var incoming := chord.normalized()
			var outgoing := incoming
			if segment > 1:
				incoming = ((points[segment - 1] - points[segment - 2]).normalized() + incoming).normalized()
			if segment + 1 < points.size():
				outgoing = (outgoing + (points[segment + 1] - points[segment]).normalized()).normalized()
			var dir := incoming.lerp(outgoing, t)
			var normal := Vector3(-dir.z, 0, dir.x).normalized()
			var width := lerpf(route.widths[segment - 1], route.widths[segment], t)
			var hand := 1 if family == 1 or i % 2 == 0 else -1
			var side := int(route.side) if route.side != 0 else (-hand if reverse else hand)
			if _place(fixtures, scene_owner, route, at, normal * side, width, surfaces, planted):
				break
			if route.side == 0 and _place(fixtures, scene_owner, route, at, -normal * side, width, surfaces, planted):
				break


static func _clear_for_pole(base: Vector3, head: Vector3, surfaces: Dictionary, planted: Dictionary) -> bool:
	var cell := _cell(base)
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			for other: Vector3 in planted.get(Vector2i(x, z), []):
				if absf(other.y - base.y) < 2.0 and base.distance_squared_to(other) < 7.0 * 7.0:
					return false
	return _clear_surface(base, base.y, head.y, true, surfaces) and _clear_surface(head, base.y, head.y, false, surfaces)


static func _clear_surface(point: Vector3, bottom: float, top: float, at_mast: bool, surfaces: Dictionary) -> bool:
	var planar := Vector2(point.x, point.z)
	for segment: Dictionary in surfaces.get(_cell(point), []):
		var a: Vector3 = segment.a
		var b: Vector3 = segment.b
		var start := Vector2(a.x, a.z)
		var delta := Vector2(b.x - a.x, b.z - a.z)
		var t := (planar - start).dot(delta) / maxf(.000001, delta.length_squared())
		# Each deck ends at its transverse profile. A circular cap beyond it
		# would look like an overhead obstruction beside a continuous uphill road.
		var end_margin := .28 / maxf(.01, delta.length())
		if t < -end_margin or t > 1.0 + end_margin:
			continue
		t = clampf(t, 0.0, 1.0)
		var level := lerpf(a.y, b.y, t)
		var radius := lerpf(segment.w0, segment.w1, t)
		var clearance := level - bottom
		if clearance > .60 and level < top + 1.4:
			# The shaft and head must clear the underside of an overlapping deck.
			if planar.distance_squared_to(start + delta * t) < (radius + .25) * (radius + .25):
				return false
		elif at_mast and absf(clearance) <= .60:
			# Map the two Northspan outer walk widths back to their asphalt widths.
			var open := radius - .88 if segment.family == 1 else lerpf(3.70, 7.23, (radius - 6.40) / (10.77 - 6.40))
			if planar.distance_squared_to(start + delta * t) < (open + .24) * (open + .24):
				return false
	return true


func _place(fixtures: Node3D, owner_node: Node, route: Dictionary, at: Vector3,
		outward: Vector3, width: float, surfaces: Dictionary, planted: Dictionary) -> bool:
	var axes := Basis(Vector3.UP.cross(outward), Vector3.UP, outward)
	if route.family == 2:
		var strip := TunnelStrip.instantiate() as Node3D
		strip.transform = Transform3D(axes, at + outward * minf(width * .36, 2.05) + Vector3.UP * float(route.ceiling))
		strip.set_meta(&"mount_height", float(route.ceiling) - .209)
		_add(fixtures, strip, "TunnelStrip", owner_node, route.piece)
		return true
	var pedestrian: bool = route.family == 1
	var boulevard: bool = not pedestrian and (width >= 8.5 or route.kind in ["viaduct", "rail_road"])
	var base := at + outward * (width - (.40 if pedestrian else .93)) + Vector3.UP * WALK_LEVEL
	var head := base - outward * (2.12 if boulevard else .86) + Vector3.UP * (7.16 if boulevard else 4.12)
	if not _clear_for_pole(base, head, surfaces, planted):
		return false
	planted.get_or_add(_cell(base), []).append(base)
	if boulevard:
		if not _boulevard_mesh:
			_boulevard_mesh = Streets.new()._model("boulevard_lamp", 0).mesh
			_boulevard_mesh.resource_name = "Luma Bay boulevard lantern"
			_mast_shape = CylinderShape3D.new()
			_mast_shape.radius = .17
			_mast_shape.height = 5.8
		var pole := MeshInstance3D.new()
		pole.mesh = _boulevard_mesh
		pole.transform = Transform3D(axes, base)
		_add(fixtures, pole, "Boulevard", owner_node, route.piece)
		var body := StaticBody3D.new()
		body.name = "MastBody"
		pole.add_child(body)
		body.owner = owner_node
		var collider := CollisionShape3D.new()
		collider.name = "Mast"
		collider.shape = _mast_shape
		collider.position.y = _mast_shape.height * .5
		body.add_child(collider)
		collider.owner = owner_node
		var lens := _marker(pole, Streets.BOULEVARD_LENS - Vector3.UP * .11, Vector3(0, -1, -.52), "boulevard", owner_node)
		if route.kind == "viaduct":
			lens.set_meta(&"raised_deck", true)
	else:
		var pole := Marina.instantiate() as Node3D
		pole.transform = Transform3D(axes, base - outward * MARINA_MAST_Z)
		_add(fixtures, pole, "Marina", owner_node, route.piece)
		var source: Dictionary = Streets.Furniture.LOCAL_LIGHTS.marina_streetlamp
		_marker(pole, source.lens, source.beam, "marina", owner_node)
	return true


static func _add(parent: Node3D, prop: Node3D, prefix: String, owner_node: Node, piece: int) -> void:
	prop.name = "%s%03d" % [prefix, parent.get_child_count() + 1]
	prop.set_meta(&"road_piece", piece)
	parent.add_child(prop)
	prop.owner = owner_node


static func _marker(parent: Node3D, at: Vector3, beam: Vector3, fixture: String, owner_node: Node) -> Marker3D:
	var source := Marker3D.new()
	source.name = "Lens%03d" % (parent.get_child_count() + 1)
	source.position = at
	source.set_meta(&"beam", beam.normalized())
	source.set_meta(&"fixture", fixture)
	source.add_to_group(&"road_kit_lamp", true)
	if fixture == "tunnel":
		source.add_to_group(&"road_kit_day_lamp", true)
	parent.add_child(source)
	source.owner = owner_node
	return source

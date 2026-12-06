extends RefCounted

const Library := preload("res://scripts/streetscape/street_library.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const Roads := preload("res://scripts/roads/road_builder.gd")
const ASPHALT_LEVEL := Roads.DECK + .014
const WALK_LEVEL := ASPHALT_LEVEL + .15
const ASTER_STOP := Vector2(115.15, -558.85)
const LOCAL_LIGHTS := {
	"aster_wayfinder": {"lens": Vector3(0, 2.37, -.19), "beam": Vector3(0, -1, .14),
			"range": 3.2, "color": Color("#fff0cf"), "energy": .85},
	"ocean_bus_shelter": {"lens": Vector3(-.24, 2.45, -.43), "beam": Vector3(0, -1, .34),
			"range": 5.5, "color": Color("#ffe4bb"), "energy": 1.65},
	"marina_streetlamp": {"lens": Vector3(0, 3.49, -.39), "beam": Vector3(0, -1, -.16),
			"range": 14.0, "color": Color("#ffcd96"), "energy": 3.3},
}


static func template(id: String) -> Dictionary:
	var scene := load("res://assets/streetscape/%s.glb" % id) as PackedScene
	if not scene:
		return {}
	var prop := scene.instantiate() as Node3D
	var visual := prop as MeshInstance3D
	if not visual:
		visual = prop.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	var extent := visual.mesh.get_aabb().size
	var model := {"mesh": visual.mesh, "label": {}, "colliders": [],
			"view_distance": clampf(extent.length() * 52.0, 85.0, 390.0)}
	for collider: CollisionShape3D in prop.find_children("*", "CollisionShape3D", true, false):
		var body := collider.get_parent() as StaticBody3D
		model.colliders.append([body.transform * collider.transform, collider.shape])
	prop.free()
	return model


static func add_collision(parent: Node3D, model: Dictionary, pose: Transform3D, id: String) -> void:
	if model.colliders.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = id.to_pascal_case()
	body.set_meta("street_id", id)
	body.transform = pose
	for box: Array in model.colliders:
		var collider := CollisionShape3D.new()
		collider.shape = box[1]
		collider.transform = box[0]
		body.add_child(collider)
	parent.add_child(body, true)


static func _add(props: Array, id: String, at: Vector2, yaw: float, lift: float) -> void:
	if Library.MODELS.has(id):
		props.append({"kind": id, "position": Vector3(at.x, Terrain.surface_at(at.x, at.y) + lift, at.y),
				"rotation": yaw})


static func _platform(parent: Node3D, edge: float, z: float, side: float) -> void:
	# Flush with the road builder's sidewalk, with the original crossfall under the fixtures.
	var x := edge + side * 2.0
	var top := Terrain.surface_at(x, z) + WALK_LEVEL
	var dx := (Terrain.surface_at(x + 2, z) - Terrain.surface_at(x - 2, z)) / 4.0
	var dz := (Terrain.surface_at(x, z + 7) - Terrain.surface_at(x, z - 7)) / 14.0
	var up := Vector3(-dx, 1, -dz).normalized()
	var along := Vector3(0, dz, 1).normalized()
	var size := Vector3(4.0, .34, 15.0)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = Surfaces.road("curb", Roads.COLORS.curb)
	var pad := MeshInstance3D.new()
	pad.name = "BoardingPad"
	pad.mesh = mesh
	pad.transform = Transform3D(Basis(up.cross(along), up, along), Vector3(x, top, z) - up * size.y * .5)
	parent.add_child(pad, true)
	var paving := PlaneMesh.new()
	paving.size = Vector2(size.x, size.z)
	paving.material = Surfaces.road("sidewalk", Roads.COLORS.sidewalk)
	var wearing_surface := MeshInstance3D.new()
	wearing_surface.mesh = paving
	wearing_surface.position.y = size.y * .5 + .003
	wearing_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(wearing_surface)
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	pad.add_child(body)


static func _row(props: Array, id: String, start: Vector3, count: int, advance: Vector3, yaw := PI) -> void:
	if not Library.MODELS.has(id):
		return
	for index in count:
		props.append({"kind": id, "position": start + advance * index, "rotation": yaw})


static func _avenue_fixtures(props: Array, roads: Array) -> void:
	const VARIANTS := {"bin": "mission_recycling_bin", "hydrant": "mirador_hydrant"}
	var avenues: Array[Dictionary] = []
	for road: Dictionary in roads:
		if road.kind == "avenue" and str(road.id).begins_with("grid_"):
			avenues.append(road)
	for prop: Dictionary in props:
		var id: String = VARIANTS.get(prop.kind, "")
		if not Library.MODELS.has(id):
			continue
		var at := Vector2(prop.position.x, prop.position.z)
		# Vary the street furniture from block to block while keeping fixture locations predictable.
		if posmod(floori(at.x / 96.0) + floori(at.y / 96.0), 3) != 0:
			continue
		for road: Dictionary in avenues:
			var points: PackedVector3Array = road.points
			var a := Vector2(points[0].x, points[0].z)
			var b := Vector2(points[-1].x, points[-1].z)
			var foot := Geometry2D.get_closest_point_to_segment(at, a, b)
			var from_curb := at.distance_to(foot) - float(road.width) * .5
			if from_curb < .7 or from_curb > float(road.sidewalk) - .9:
				continue
			var outward := (at - foot).normalized()
			at += outward * .55 if prop.kind == "bin" else -outward * (from_curb - .72)
			prop.kind = id
			prop.position = Vector3(at.x, Terrain.surface_at(at.x, at.y) + WALK_LEVEL, at.y)
			break


static func _parking_fixtures(props: Array, spaces: Array[Transform3D]) -> void:
	if not Library.MODELS.has("mesa_parking_meter"):
		return
	var blocks := Rect2(-570, -910, 1480, 1300)
	var has_chargers := Library.MODELS.has("seabright_charging_post")
	var available := 0
	for slot in range(0, spaces.size(), 7):
		var pose := spaces[slot]
		# Local X points from the parked car towards the curb. Keep the meter by the front bumper.
		var point := pose * Vector3(2.07, 0, -2.55)
		var at := Vector2(point.x, point.z)
		if not blocks.has_point(at):
			continue
		var occupied := props.any(func(prop: Dictionary) -> bool:
			return at.distance_squared_to(Vector2(prop.position.x, prop.position.z)) < 1.65 * 1.65)
		if not occupied:
			var id := "seabright_charging_post" if has_chargers and available % 7 == 3 else "mesa_parking_meter"
			_add(props, id, at, atan2(-pose.basis.x.x, -pose.basis.x.z), WALK_LEVEL)
			available += 1


static func front_fence(props: Array, lot: Dictionary, gate: Vector2, across: Vector2) -> bool:
	const ID := "montara_picket_fence"
	var address := str(lot.id).hash()
	if not Library.MODELS.has(ID) or posmod(address, 7) != 4:
		return false
	var step := float(Library.MODELS.get(ID).snap_x)
	var count := mini(3, floori((float(lot.width) * .5 - 2.35) / step))
	if count < 1:
		return false
	var reach := across * (2.0 + step * count)
	var left := gate - reach
	var right := gate + reach
	if absf(Terrain.surface_at(left.x, left.y) - Terrain.surface_at(right.x, right.y)) > .18:
		return false
	# Follow the grade separately on each side and preserve the original approach to the door.
	for side: float in [-1, 1]:
		var advance := across * side * step
		var start := gate + across * side * (2.0 + step * .5)
		var end := start + advance * (count - 1)
		var level := (Terrain.surface_at(start.x, start.y) + Terrain.surface_at(end.x, end.y)) * .5
		_row(props, ID, Vector3(start.x, level, start.y), count, Vector3(advance.x, 0, advance.y), lot.rotation)
	return true


static func place(parent: Node3D, layout: Dictionary, quay_floor: float, parking: Array[Transform3D]) -> void:
	var props: Array = layout.props
	_avenue_fixtures(props, layout.roads)
	_parking_fixtures(props, parking)
	# Stop platforms stay behind the pedestrian through-route on each side of the street.
	var stops := [
		[Vector2(117, -560), 113.8, -560.0, 1.0],
		[Vector2(-397, -638), -393.8, -638.0, -1.0],
		[Vector2(1045, 402), 1046.2, 402.0, -1.0],
	]
	if Library.MODELS.has("ocean_bus_shelter"):
		for prop: Dictionary in props:
			if prop.kind == "palm" and Vector2(prop.position.x, prop.position.z).distance_to(Vector2(114.09, -556)) < .1:
				# Keep the mature palm in the planting strip beside the boarding pad.
				prop.position = Vector3(119.8, Terrain.surface_at(119.8, -553.4), -553.4)
		for stop: Array in stops:
			var old_position: Vector2 = stop[0]
			var edge: float = stop[1]
			var z: float = stop[2]
			var side: float = stop[3]
			for index in props.size():
				var old: Dictionary = props[index]
				if old.kind == "bus_stop" and Vector2(old.position.x, old.position.z).is_equal_approx(old_position):
					props.remove_at(index)
					break
			_platform(parent, edge, z, side)
			var x := edge + side * 1.85
			var facing := side * PI * .5
			var aster := old_position == Vector2(117, -560)
			# From the northern sidewalk the flag post clears the timetable on the rear glazing.
			_add(props, "ocean_bus_shelter", ASTER_STOP if aster else Vector2(x, z), facing, WALK_LEVEL)
			_add(props, "mission_recycling_bin", Vector2(x, z - side * 3.9), facing, WALK_LEVEL)
			_add(props, "palisade_bench", Vector2(x, z + side * (5.8 if aster else 5.0)), facing, WALK_LEVEL)
		_add(props, "aster_wayfinder", Vector2(116.5, -566.2), .18, WALK_LEVEL)
	if Library.MODELS.has("valencia_bike_rack"):
		for prop: Dictionary in props:
			if prop.kind == "bike_rack" and Vector2(prop.position.x, prop.position.z).distance_to(Vector2(85, -710)) < .1:
				prop.kind = "valencia_bike_rack"
				prop.position = Vector3(86.8, Terrain.surface_at(86.8, -710) + WALK_LEVEL, -710)
				prop.rotation = -PI * .5
				prop.scale = 1.0
				break
	if Library.MODELS.has("juniper_stop_post"):
		for prop: Dictionary in props:
			if prop.kind == "bus_stop" and Vector2(prop.position.x, prop.position.z).is_equal_approx(Vector2(561, -109)):
				prop.kind = "juniper_stop_post"
				prop.position = Vector3(566.95, Terrain.surface_at(566.95, -84) + WALK_LEVEL, -84)
				prop.rotation = -PI * .5
				prop.scale = 1.0
				break
	for z: float in [-600, -120]:
		_add(props, "coral_crossing_signal", Vector2(110.75, z - 16.2), PI, WALK_LEVEL)
		_add(props, "coral_crossing_signal", Vector2(110.75, z + 16.2), 0, WALK_LEVEL)
		for x: float in [-380, 100, 580]:
			_add(props, "mission_signal_cabinet", Vector2(x + 13.1, z - 19.75), PI * .5, WALK_LEVEL)
			for side: float in [-1, 1]:
				# The hinge meets the curb. The narrow casting sits in the gutter outside the traffic lane.
				_add(props, "seacliff_storm_drain", Vector2(x + side * 9.67, z - side * 25),
						-side * PI * .5, ASPHALT_LEVEL)
	for x: float in [-97.0, 20.0]:
		for side: float in [-1, 1]:
			_add(props, "cabrillo_planter", Vector2(x, -1007 + side * 2.8), side * .47, .22)
	for at: Vector2 in [Vector2(112.9, -640.75), Vector2(-367.1, -80.0)]:
		_add(props, "bayview_mailbox", at, PI * .5, WALK_LEVEL)
	_add(props, "paseo_refill", Vector2(61.9, -719.5), -PI * .5, .20)
	_add(props, "cedar_litter_basket", Vector2(70.65, -716.55), -.12, .20)
	_add(props, "cedar_litter_basket", Vector2(69.0, -800.0), PI * .5, .20)
	if Library.MODELS.has("cypress_hedge"):
		var step := float(Library.MODELS.get("cypress_hedge").snap_x)
		for i in 6:
			_add(props, "cypress_hedge", Vector2(118.45, -560 + (i - 2.5) * step), PI * .5, 0)
	if Library.MODELS.has("embarcadero_railing"):
		var step := float(Library.MODELS.get("embarcadero_railing").snap_x)
		# Two runs along the freight-side edge. Leave an opening for the transverse walkway.
		_row(props, "embarcadero_railing", Vector3(1530, quay_floor + .045, -879.9), 8, Vector3.RIGHT * step)
		_row(props, "embarcadero_railing", Vector3(1560, quay_floor + .045, -879.9), 7, Vector3.RIGHT * step)
	_row(props, "marina_streetlamp", Vector3(1533.4, quay_floor + .045, -882.7), 3, Vector3.RIGHT * 21.0)
	_row(props, "sunset_dumpster", Vector3(1622.5, quay_floor + .04, -878.1), 2, Vector3.RIGHT * 3.2)
	if Library.MODELS.has("bayline_chainlink_fence"):
		var step := float(Library.MODELS.get("bayline_chainlink_fence").snap_x)
		# Two bays at the rear of the workshop yard leave a drive-through opening between them.
		for x: float in [1597.8, 1622.5]:
			_row(props, "bayline_chainlink_fence", Vector3(x + step * .5, quay_floor, -861.8),
					6, Vector3.RIGHT * step, 0)
	# Pairs of removable posts mark the two yard crossings on the public quay walk.
	_row(props, "harbor_removable_bollard", Vector3(1515.3, quay_floor + .044, -849.5), 2, Vector3.RIGHT * 2.4)
	_row(props, "harbor_removable_bollard", Vector3(1551.2, quay_floor + .045, -831.2), 2, Vector3.BACK * 2.4)
	if Library.MODELS.has("breakwater_lifebuoy"):
		for x: float in [1519.35, 1631.7]:
			props.append({"kind": "breakwater_lifebuoy", "position": Vector3(x, quay_floor, -893.6), "rotation": PI})

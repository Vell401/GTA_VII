extends Node
## Opaque room envelopes and the leaves of their doors always render normally.
## Only whole static batches contained within an enclosed room can be suppressed.
## Insets stop at the room-facing surfaces of the walls, floor and ceiling.
const INSETS := {
	"armory": AABB(Vector3(-17.75,.015,-36.245),Vector3(7.90,3.22,8.995)),
	"studio": AABB(Vector3(-12.4,-4.81,-11.47),Vector3(24.8,4.23,25.89)),
	"glasshouse": AABB(Vector3(12.88,-4.81,-9.27),Vector3(14.26,4.38,22.84)),
	"bunker": AABB(Vector3(-26.56,-6.01,3.20),Vector3(7.05,3.27,11.10))
}
const ARMORY_EYES := AABB(Vector3(-18.5,-.4,-37.0),Vector3(9.4,4.15,11.55))
const UNDERGROUND_EYES := AABB(Vector3(-27.7,-6.6,-12.0),Vector3(55.45,6.53,27.2))
const GLASSHOUSE_EYES := AABB(Vector3(12.0,-5.3,-10.0),Vector3(15.85,5.25,24.5))
const BUNKER_EYES := AABB(Vector3(-27.15,-6.55,2.50),Vector3(15.15,5.90,12.5))

var estate: Node3D
var members: Dictionary = {}
var displayed: Dictionary = {}
var interior_lights: Array[Light3D] = []
var light_rooms: Dictionary = {}
var previous_eye := Vector3.INF
var visible_rooms := 0

static func install(home: Node3D) -> void:
	var controller = new()
	controller.name = "EnclosedRoomDetails"
	home.add_child(controller)


func _ready() -> void:
	estate = get_parent()
	for key: String in INSETS:
		members[key] = []
		displayed[key] = true
	for item: Node in estate.get_children():
		if item is MultiMeshInstance3D and item.visible:
			var group := String(item.name).get_slice("_room_", 1)
			if INSETS.has(group) and INSETS[group].encloses(item.transform * item.get_aabb()):
				members[group].append(item)
	# A lamp can affect a visible surface beyond its housing. Only include lamps
	# whose whole influence sphere fits inside the same opaque room.
	for source: Light3D in estate.find_children("*", "Light3D", true, false):
		if not source.visible:
			continue
		if RenderingServer.get_current_rendering_method() == "gl_compatibility":
			interior_lights.append(source)
		if not source is OmniLight3D:
			continue
		var point := estate.to_local(source.global_position)
		var radius := float(source.omni_range) * Vector3.ONE
		var influence := AABB(point - radius, 2.0 * radius)
		for group: String in INSETS:
			if INSETS[group].encloses(influence):
				if interior_lights.has(source):
					light_rooms[source] = group
				else:
					members[group].append(source)
				break


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		_show_all()
		return
	var eye := estate.to_local(camera.global_position)
	var basement: bool = UNDERGROUND_EYES.has_point(eye) or estate.pool_open or estate.pool_amount > 0.0
	var passages: Node = estate.secrets
	_display("studio", basement)
	_display("armory", ARMORY_EYES.has_point(eye) or passages.is_open("armory") or passages.fraction("armory") > 0.0)
	_display("glasshouse", basement and (GLASSHOUSE_EYES.has_point(eye) or passages.is_open("glasshouse") or passages.fraction("glasshouse") > 0.0))
	_display("bunker", basement and (BUNKER_EYES.has_point(eye) or passages.is_open("bunker") or passages.fraction("bunker") > 0.0))
	if not interior_lights.is_empty():
		var rooms := displayed.hash()
		if rooms != visible_rooms or eye.distance_squared_to(previous_eye) > 1:
			_limit_interior_lights(camera.global_position)
			previous_eye = eye
			visible_rooms = rooms


func _limit_interior_lights(eye: Vector3) -> void:
	# GLES has a per-view light limit. Leave room for the four gate lamps and exterior lighting.
	var ranking: Array[Vector2] = []
	for index in interior_lights.size():
		var lamp := interior_lights[index]
		if light_rooms.has(lamp) and not displayed[light_rooms[lamp]]:
			lamp.hide()
			continue
		var reach: float = lamp.omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range
		var distance := maxf(0, eye.distance_to(lamp.global_position) - reach * .5)
		ranking.append(Vector2(distance, index))
	ranking.sort()
	for rank in ranking.size():
		interior_lights[int(ranking[rank].y)].visible = rank < 22


func _display(room: String, wanted: bool) -> void:
	if displayed[room] == wanted:
		return
	displayed[room] = wanted
	for visual: VisualInstance3D in members[room]:
		visual.visible = wanted


func _show_all() -> void:
	for room: String in members:
		_display(room, true)


func _exit_tree() -> void:
	_show_all()

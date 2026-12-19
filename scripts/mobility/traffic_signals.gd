extends Node3D

## Both the lenses and the movement controllers read the same clock. Phases
## belong to local junction axes, including when a whole section is rotated.
enum Aspect { RED, AMBER, GREEN }
const GREEN_MS := 12000
const AMBER_MS := 3000
const ALL_RED_MS := 1000
const HALF_CYCLE_MS := GREEN_MS + AMBER_MS + ALL_RED_MS
const OPTICS := preload("res://shaders/pacific_signal.gdshader")
const LENSES := ["Pacific red", "Pacific amber", "Pacific green"]
const TINT := [Color("ff0509"), Color("ff8c03"), Color("00ff57")]
const Parts := preload("res://scripts/roads/road_parts.gd")
const MODEL := "res://assets/streetscape/pacific_mast_signal.glb"
const JUNCTIONS := ["avenue_t", "avenue_cross", "street_t", "street_cross", "avenue_street_t"]

## Installed masts retain their junction's local phase when exported. Manual
## placements follow the nearest map axis as the editor rotates the object.
@export_storage var phase := -1
@export_storage var single_lane := false
static var _materials: Dictionary = {}
var _windows: Array[Dictionary] = []
var _shown := -1


## Every fixed approach belongs to one of two phases. Animate six shared
## materials per network instead of polling and rebinding every mast.
class PhaseClock extends Node3D:
	var lenses: Array[ShaderMaterial] = []
	var _read: Callable
	var _shown := Vector2i(-1, -1)

	func _init(read: Callable, lens: Callable) -> void:
		_read = read
		for axis in 2:
			for color in LENSES.size():
				lenses.append(lens.call(color, false).duplicate())
		advance(Time.get_ticks_msec())

	func _process(_delta: float) -> void:
		advance(Time.get_ticks_msec())

	func advance(now: int) -> void:
		for axis in 2:
			var current: int = _read.call(axis, now)
			if current == _shown[axis]:
				continue
			_shown[axis] = current
			for color in LENSES.size():
				var lens := lenses[axis * LENSES.size() + color]
				lens.set_shader_parameter("lit", color == current)


static func aspect(phase: int, msec: int = -1) -> Aspect:
	if phase < 0:
		return Aspect.GREEN
	var now := Time.get_ticks_msec() if msec < 0 else msec
	var elapsed := (now + phase * HALF_CYCLE_MS) % (2 * HALF_CYCLE_MS)
	if elapsed < GREEN_MS:
		return Aspect.GREEN
	if elapsed < GREEN_MS + AMBER_MS:
		return Aspect.AMBER
	return Aspect.RED


static func allows(phase: int, msec: int = -1) -> bool:
	return aspect(phase, msec) == Aspect.GREEN


static func rebuild(parent: Node3D, pieces: Array, scene_owner: Node = null) -> void:
	var previous := parent.get_node_or_null("TrafficSignals")
	if previous:
		previous.free()
	var fixtures: Node3D
	var source: PackedScene
	for index in pieces.size():
		var piece: Dictionary = pieces[index]
		if piece.id not in JUNCTIONS:
			continue
		if not fixtures:
			source = load(MODEL)
			# Packed scenes and manually placed signals retain standalone clocks.
			fixtures = Node3D.new() if scene_owner else PhaseClock.new(aspect, _lens)
			fixtures.name = "TrafficSignals"
			parent.add_child(fixtures)
			fixtures.owner = scene_owner
		var part: Dictionary = Parts.PARTS[piece.id]
		for slot in part.ports.size():
			var port: Dictionary = part.ports[slot]
			var out := Vector3(port.out[0], 0, port.out[1])
			var across := out.cross(Vector3.UP)
			var narrow: bool = port.profile == "street"
			# The road lighting route starts 2 m past the kerb tangent.
			# Leave room for the inside of a right turn. The plinth seats
			# 3 cm into the paving where the kerb starts to slope down.
			var start: Array = part.routes[slot].points[0]
			var tangent := Vector2(start[0], start[2]).length() - 2.0
			var edge: float = Parts.PROFILES[port.profile].x + (1.04 if narrow else .91)
			var foot := out * (tangent + .15) - across * edge + Vector3.UP * .12
			# Approach on the right, with -Z facing the approaching driver.
			# Each overhead lens sits 24 cm to the right of its lane axis.
			var mast = source.instantiate()
			mast.name = "Pacific%03d" % (fixtures.get_child_count() + 1)
			mast.phase = 0 if absf(out.x) > .9 else 1
			mast.single_lane = narrow
			mast.set_meta(&"road_piece", index)
			mast.set_meta(&"signal_port", slot)
			mast.transform = piece.pose * Transform3D(Basis(across, Vector3.UP, -out), foot)
			fixtures.add_child(mast)
			mast.owner = scene_owner


static func _lens(color: int, lit: bool) -> ShaderMaterial:
	var key := color * 2 + int(lit)
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.resource_name = LENSES[color] + (" on" if lit else " off")
		material.shader = OPTICS
		material.set_shader_parameter("tint", TINT[color])
		material.set_shader_parameter("lit", lit)
		_materials[key] = material
	return _materials[key]


func _ready() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"Extension" and single_lane:
			mesh.hide()
			continue
		for i in mesh.mesh.get_surface_count():
			var color := LENSES.find(mesh.mesh.surface_get_material(i).resource_name)
			if color >= 0:
				_windows.append({"mesh": mesh, "slot": i, "color": color})
	var clock := get_parent() as PhaseClock
	if clock and phase in [0, 1]:
		for window in _windows:
			window.mesh.set_surface_override_material(window.slot, clock.lenses[phase * LENSES.size() + window.color])
		set_process(false)
	else:
		_process(0.0)


func _process(_delta: float) -> void:
	var axis := phase if phase >= 0 else int(absf(global_basis.z.z) >= absf(global_basis.z.x))
	_show(aspect(axis))


func _show(current: Aspect) -> void:
	if current == _shown:
		return
	_shown = current
	for window in _windows:
		window.mesh.set_surface_override_material(window.slot, _lens(window.color, window.color == current))

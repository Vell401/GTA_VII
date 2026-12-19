extends AnimatableBody3D

## Use Juniper's occupied shader variant for the driver, enamel and brake lamps.
## This instance has no driving controls and never registers a traffic route.
const Traffic := preload("res://scripts/mobility/traffic_fleet.gd")
const Sounds := preload("res://scripts/audio/sounds.gd")
const PAINT := Color("#172a44")
const RATE := 16000
const DURATION := 2.0
static var _wail: AudioStreamWAV

var _body: Traffic.Batch
var _wheels: Traffic.Batch
var _mounts: PackedVector3Array
var _radius: float
var _roll := 0.0
var _lights: Array[OmniLight3D] = []
var _lenses: Array[StandardMaterial3D] = []
var _siren := AudioStreamPlayer3D.new()


func _init() -> void:
	name = "marea_patrol"
	set_meta(&"model_id", name)
	sync_to_physics = false
	collision_mask = 0
	var car := Traffic.Catalog.model("juniper")
	_body = Traffic.Batch.new(self, "Juniper", car.body, 1)
	_mounts = car.wheel_positions
	_wheels = Traffic.Batch.new(self, "Wheels", car.wheel, _mounts.size())
	_radius = car.radius
	var shape := BoxShape3D.new()
	shape.size = Vector3(car.width - .06, car.height - .32, car.length - .08)
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position.y = .16 + shape.size.y * .5
	add_child(hull)
	_lightbar(car.height)
	_siren.name = "Siren"
	_siren.position.y = 1.1
	_siren.bus = Sounds.WORLD
	_siren.process_mode = Node.PROCESS_MODE_PAUSABLE
	_siren.unit_size = 18.0
	_siren.max_distance = 105.0
	_siren.max_db = -10.0
	_siren.attenuation_filter_cutoff_hz = 4200.0
	_siren.stream = _signal_clip()
	add_child(_siren)
	stop()


func _lightbar(height: float) -> void:
	var base := StandardMaterial3D.new()
	base.albedo_color = Color("#192632")
	base.metallic = .6
	_bar(Vector3(0, height + .014, .12), Vector3(1.11, .049, .20), base)
	for side in [-1, 1]:
		var tint := Color("#ff3029") if side < 0 else Color("#2675ff")
		var lens := StandardMaterial3D.new()
		lens.albedo_color = tint.darkened(.42)
		lens.roughness = .18
		lens.emission_enabled = true
		lens.emission = tint
		_lenses.append(lens)
		_bar(Vector3(.295 * side, height + .081, .12), Vector3(.50, .085, .184), lens)
		var light := OmniLight3D.new()
		light.position = Vector3(.48 * side, height + .18, .12)
		light.light_color = tint
		light.omni_range = 3.8
		light.light_size = .22
		light.light_indirect_energy = 0.0
		light.shadow_enabled = false
		add_child(light)
		_lights.append(light)


func _bar(at: Vector3, size: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var lens := MeshInstance3D.new()
	lens.position = at
	lens.mesh = box
	add_child(lens)


## Integrate a sinusoidal frequency sweep. Both the carrier and modulation
## complete whole periods at the seam, so the short mono loop has no click.
static func _signal_clip() -> AudioStreamWAV:
	if not _wail:
		var frames := roundi(RATE * DURATION)
		var data := PackedByteArray()
		data.resize(frames * 2)
		for i in frames:
			var t := float(i) / RATE
			var phase := TAU * 815.0 * t - 235.0 * DURATION * sin(TAU * t / DURATION)
			var tone := sin(phase) + .21 * sin(2 * phase) + .09 * sin(3 * phase)
			data.encode_s16(i * 2, roundi(tone * 18600))
		_wail = AudioStreamWAV.new()
		_wail.format = AudioStreamWAV.FORMAT_16_BITS
		_wail.mix_rate = RATE
		_wail.data = data
		_wail.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_wail.loop_end = frames
	return _wail


func depart(at: Vector3, forward: Vector3) -> void:
	transform = Transform3D(Basis.looking_at(forward), at)
	reset_physics_interpolation()
	collision_layer = 2
	_roll = 0
	show()
	_siren.volume_db = -65.0
	_siren.play()


func present(travel: float, steering: float, braking: bool, elapsed: float, fade: float) -> void:
	var paint := PAINT.srgb_to_linear()
	paint.a = .75 if braking else .65
	_body.put(Transform3D.IDENTITY, paint)
	_body.finish()
	_roll = fposmod(_roll - travel / _radius, TAU)
	var roll := Basis(Vector3.RIGHT, _roll)
	for mount in _mounts:
		var axle := Basis(Vector3.UP, steering) * roll if mount.z < 0 else roll
		_wheels.put(Transform3D(axle, mount), paint)
	_wheels.finish()
	for i in 2:
		var pulse := smoothstep(-.18, .8, sin(elapsed * TAU * 1.45 + PI * i))
		_lenses[i].emission_energy_multiplier = .18 + 5.2 * pulse
		_lights[i].light_energy = .95 * pulse
	_siren.volume_linear = maxf(.0001, .23 * smoothstep(0, .6, elapsed) * (1.0 - fade))


func stop() -> void:
	collision_layer = 0
	hide()
	_siren.stop()

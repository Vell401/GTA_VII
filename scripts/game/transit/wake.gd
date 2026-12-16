extends MeshInstance3D

## Sample the hull in world space at 20 Hz. Foam is left behind on the
## waterline instead of turning with the ship or following its pitch.
const STEP := 0.05
var _trail: Array[Dictionary] = []
var _ribbon := ImmediateMesh.new()
var _beam := 0.0
var _stern := 0.0
var _age := 0.0
var _interval := 0.0
var _life := 0.0


func configure(beam: float, aft: float) -> void:
	_beam = beam
	_stern = aft
	_life = clampf(1.6 + beam * 0.4, 2.0, 5.0)
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _ribbon
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://scripts/game/transit/foam.gdshader")
	material_override = foam


func follow(pose: Transform3D, fraction: float, delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_interval += delta
	if _interval < STEP:
		return
	_age += _interval
	_interval = 0.0
	while not _trail.is_empty() and _age - _trail.front().born > _life:
		_trail.pop_front()
	_ribbon.clear_surfaces()
	# Keep recording at idle until the last wave has dispersed.
	if fraction < 0.045 and (_trail.is_empty() or not _trail.any(func(row): return row.power > 0.0)):
		_trail.clear()
		return
	_trail.append({"pose": pose, "power": smoothstep(0.06, 0.8, fraction), "born": _age})
	if _trail.size() < 2:
		return
	for side in [-1, 0, 1]:
		_band(side)


func _band(side: int) -> void:
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for row in _trail:
		var pose: Transform3D = row.pose
		var age: float = _age - row.born
		var t := age / _life
		var spread := side * (_beam * 0.83 + age * (1.0 + _beam * 0.35))
		var aft := _stern * (0.90 if side == 0 else 0.12)
		var center := pose * Vector3(spread, 0.044, aft)
		var width := _beam * (0.64 + t if side == 0 else 0.29 + t * 0.5)
		var strength: float = row.power * (1.0 - smoothstep(0.08, 1.0, t))
		for edge in [-1, 1]:
			_ribbon.surface_set_color(Color(1.0, 1.0, 1.0, strength))
			_ribbon.surface_set_uv(Vector2(edge, row.born))
			_ribbon.surface_add_vertex(center + pose.basis.x * (width * edge))
	_ribbon.surface_end()


func clear() -> void:
	_trail.clear()
	_ribbon.clear_surfaces()

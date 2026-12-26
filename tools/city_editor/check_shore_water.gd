extends SceneTree

const Water := preload("res://scripts/terrain/shore_water.gd")
const Ground := preload("res://tools/city_editor/ground.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const SHORE := {"op": "island", "points": [[-208, -180], [150, -156], [218, -90],
		[18, -35], [25, 61], [224, 123], [138, 197], [-208, 253]]}
var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	_review.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _distances(ring: PackedVector2Array) -> void:
	var field := Water.distances(ring)
	var img: Image = field.image
	var rect: Vector4 = field.region
	var step := Vector2(rect.z, rect.w) / Vector2(img.get_size())
	_check(img.get_width() <= Water.LONG_SIDE and img.get_height() <= Water.LONG_SIDE, "Bounded shore texture")
	_check(is_equal_approx(step.x, step.y), "Square cells in metres")
	var test := [Vector2i.ZERO, img.get_size() - Vector2i.ONE]
	for i in ring.size():
		for f in [.0, .34, .71]:
			var p := ring[i - 1].lerp(ring[i], f)
			for offset in [Vector2.ZERO, Vector2(-14, 11), Vector2(34, 43), Vector2(-36, -22)]:
				test.append(Vector2i(((p + offset - Vector2(rect.x, rect.y)) / step).floor()))
	for pixel: Vector2i in test:
		var point := Vector2(rect.x, rect.y) + (Vector2(pixel) + Vector2.ONE * .5) * step
		var expected := Water.DEPTH_RANGE
		for i in ring.size():
			var q := Geometry2D.get_closest_point_to_segment(point, ring[i - 1], ring[i])
			expected = minf(expected, point.distance_to(q))
		var actual := img.get_pixelv(pixel).r * Water.DEPTH_RANGE
		_check(absf(actual - expected) < Water.DEPTH_RANGE / 510.0 + .005,
				"Distance from %s to the nearest shore" % point)


func _review() -> void:
	var ring := PackedVector2Array()
	for pair: Array in SHORE.points:
		ring.append(Vector2(pair[0], pair[1]))
	_distances(ring)
	ring.reverse()
	_distances(ring)
	_distances(PackedVector2Array([Vector2(-5500, -1800), Vector2(4550, 1300), Vector2(-3370, 2000)]))
	var ground := Ground.new()
	root.add_child(ground)
	var layout := Layout.new()
	ground.refresh(layout, [], [SHORE])
	var ocean := ground.get_node(^"Island/Ocean") as MeshInstance3D
	var sea := ocean.material_override as ShaderMaterial
	_check(sea != null and sea.shader == Water.SEA and sea.get_shader_parameter("shore_distance") is Texture2D,
			"Island uses its own distance field")
	_check(ground.material.get_shader_parameter("shore_distance") == sea.get_shader_parameter("shore_distance"),
			"Dry and wet sand meet at a common contour")
	var raised := [SHORE, {"op": "raise", "points": [[-200, 21]], "radius": 17, "strength": 3.2}]
	ground.refresh(layout, [], raised)
	_check(ocean.material_override == sea, "Reuse the field when the waterline did not move")
	var bank := ground.get_node(^"Island/Foreshore") as MeshInstance3D
	_check(bank.material_override != null and bank.material_override.shader == Water.BEACH,
			"Newly sculpted bank carries wet sand")
	ground.refresh(layout)
	_check(not ground.has_node(^"Island"), "Removing the island removes its water")
	_check(ground.material.get_shader_parameter("shore_distance") == null
			and ground.material.get_shader_parameter("shore_metres") == 0.0, "Clear the former island fringe")
	ground.free()

	var baked := Node3D.new()
	Ground.export_terrain(baked, layout, [], [SHORE])
	var packed := PackedScene.new()
	_check(packed.pack(baked) == OK, "Water packs as resources")
	baked.free()
	var scene := packed.instantiate()
	var baked_sea := scene.get_node(^"Terrain/Island/Ocean") as MeshInstance3D
	var exported := baked_sea.material_override as ShaderMaterial
	_check(exported != null and exported.shader == Water.SEA and exported.get_shader_parameter("shore_distance") is Texture2D,
			"Export carries the shallows without an editor controller")
	scene.free()
	print("SHORE_WATER_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

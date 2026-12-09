extends RefCounted

const Surface := preload("res://scripts/world/surface_materials.gd")
const Hedge := preload("res://assets/streetscape/cypress_hedge.glb")
const STONE := ["#b69875", "#ba9c7d", "#a98b71", "#c5ab8d"]


static func build(home: Node3D) -> void:
	for index in STONE.size():
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color(STONE[index])
		stone.roughness = .89
		Surface.triplanar_normal(stone, Surface.PAVING_NORMAL, .72, .35)
		home.materials["drive_stone_" + str(index)] = stone
	# Coursed flagstones lead through the arch and turn along the outside hedge.
	_walk(home, Vector2(0, 33.25), 6.0, 35, false)
	_walk(home, Vector2(14.5, 53.75), 6.0, 35, true)
	for side in [-1, 1]:
		for bed in 2:
			var z := 35.4 + bed * 10.1
			home.box(side * 7.6, .16, z, 5.3, .32, 8.5, "tile_light", true)
			home.box(side * 7.6, .32, z, 4.93, .12, 8.15, "earth")
			for plant in 3:
				home._plant(side * (6.2 + (plant % 2) * 1.7), .38, z - 2.7 + plant * 2.6, .73, plant == 1)
	for i in range(-5, 12):
		var hedge := Hedge.instantiate() as Node3D
		hedge.position = Vector3(i * 2.4, 0, 57.7)
		home.add_child(hedge)
	for x: float in [-16, -9, 6, 18, 30]:
		home._tree(x, 59, 0, .83)


static func _walk(home: Node3D, center: Vector2, width: float, length: int, across: bool) -> void:
	var size := Vector2(length, width) if across else Vector2(width, length)
	home.box(center.x, -.035, center.y, size.x, .14, size.y, "earth", true)
	var course_count := length
	for row in course_count:
		var edge := -width * .5
		for column in 5:
			if edge >= width * .5:
				break
			var span := minf(1.5 if column > 0 or row % 2 == 0 else .75, width * .5 - edge)
			var mid := edge + span * .5
			var run := row + .5 - length * .5
			var offset := Vector2(run, mid) if across else Vector2(mid, run)
			var tile := Vector2(.987, span - .014) if across else Vector2(span - .014, .987)
			home.box(center.x + offset.x, .043, center.y + offset.y, tile.x, .024, tile.y,
					"drive_stone_" + str((row * 3 + column * 5 + row / 4) % STONE.size()))
			edge += span

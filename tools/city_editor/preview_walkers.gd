extends Node3D

const Crowd := preload("res://scripts/life/pedestrians.gd")
var _specification: Array = []
var _crowd: Crowd


func refresh(specification: Array, walker: CharacterBody3D, camera: Camera3D) -> void:
	if _specification == specification:
		return
	_specification = specification
	if is_instance_valid(_crowd):
		_crowd.free()
	if specification.is_empty():
		return
	var routes: Array[Dictionary] = []
	for item: Dictionary in specification:
		var line := Curve3D.new()
		for point: Array in item.points:
			line.add_point(Vector3(point[0], point[1], point[2]))
		routes.append({"curve": line, "length": line.get_baked_length(), "count": int(item.count),
			"lane": float(item.get("lane", .35)), "workwear": item.get("workwear", false)})
	_crowd = Crowd.new()
	add_child(_crowd)
	_crowd.setup(routes, walker, Callable(), camera)

extends SceneTree

const City := preload("res://scenes/luma_bay.tscn")
const Terrain := preload("res://scripts/world/terrain.gd")
const Bluff := preload("res://scripts/districts/lomas_bluff.gd")
var space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var city := City.instantiate() as Node3D
	root.add_child(city)
	await physics_frame
	await physics_frame
	space = city.get_world_3d().direct_space_state
	var errors := PackedStringArray()
	var ground_checks := 0
	var road_checks := 0
	var max_ground_error := 0.0
	for z in range(-73, 614, 7):
		var shore := Bluff._shore_x(z, Terrain.coast_distance)
		for offset in [-16.1, -8.7, -0.5, 1.15, 2.85, 7.3, 10.1, 21.3, 33.65, 44.1]:
			var x: float = shore + offset
			var y := Terrain.surface_at(x, z)
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.18, z), Vector3(x, y - 0.18, z))
			var hit := _hit(query, "CoastalTerrain/Tile_")
			if hit.is_empty():
				_failure(errors, "Bluff floor missing at " + str(Vector3(x, y, z)))
			else:
				max_ground_error = maxf(max_ground_error, absf(float(hit.position.y) - y))
			ground_checks += 1
	for route: Dictionary in city._traffic._routes:
		if route.get("id", "") not in ["lomas_paseo", "lomas_cumbre"]:
			continue
		var curve: Curve3D = route.curve
		var count := ceili(curve.get_baked_length() / 0.37)
		for i in count:
			var wheel := curve.sample_baked(curve.get_baked_length() * i / count)
			var query := PhysicsRayQueryParameters3D.create(wheel + Vector3.UP * 0.70, wheel - Vector3.UP * 0.70)
			var hit := space.intersect_ray(query)
			if hit.is_empty() or not str(hit.collider.get_path()).contains("/RoadNetwork/"):
				_failure(errors, "Exposed ground on %s at %s" % [route.id, wheel])
			road_checks += 1
	if road_checks == 0 or max_ground_error > 0.025:
		_failure(errors, "Missing traffic routes or a discrepancy between ground mesh and height lookup.")
	print("LOMAS_GROUND_CHECK ", JSON.stringify({"cliff_samples": ground_checks,
			"max_ground_error_m": max_ground_error, "road_samples": road_checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _hit(query: PhysicsRayQueryParameters3D, section: String) -> Dictionary:
	for i in 5:
		var hit := space.intersect_ray(query)
		if hit.is_empty() or str(hit.collider.get_path()).contains(section):
			return hit
		var exclude := query.exclude
		exclude.append(hit.rid)
		query.exclude = exclude
	return {}


func _failure(errors: PackedStringArray, message: String) -> void:
	if errors.size() < 12:
		errors.append(message)

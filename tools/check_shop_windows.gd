extends SceneTree

const City := preload("res://scenes/luma_bay.tscn")
const Buildings := preload("res://scripts/buildings/building_builder.gd")
const Retail := preload("res://scripts/buildings/retail_interior.gd")
const Streaming := preload("res://scripts/world/city_streamer.gd")
const SITES := {"L_11_00_1_1": "POPPY BAKERY", "L_03_04_0_1": "PALM BOOKS", "L_07_05_0_1": "CEDAR MARKET"}

var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var city := City.instantiate()
	root.add_child(city)
	await physics_frame
	await physics_frame
	var streamer: Node3D = city._streamer
	var world: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = 0.36
	var totals: Dictionary = city._stats.buildings
	var shelves_found := 0
	var clear_positions := 0
	var sites := 0
	for lot: Dictionary in city._layout.lots:
		if not SITES.has(lot.id):
			continue
		sites += 1
		var axes := Basis(Vector3.UP, lot.rotation)
		var normal := -axes.z
		var wall: Vector3 = lot.position + normal * lot.depth * Buildings.MIDRISE_FOOTPRINT.y * 0.5
		var viewer := wall + normal * 7.45
		streamer.warm_at(viewer)
		var first := _sections(streamer, lot, SITES[lot.id])
		if first.size() != 2:
			errors.append("%s has %d furnished sections at the window" % [lot.id, first.size()])
		shelves_found += first.size()
		for offset: float in [-13.6, -5.6, 2.4]:
			var eye := viewer + axes.x * offset
			var floor_y: float = city._surface_y(Vector2(eye.x, eye.z), eye.y + 2.2)
			if not is_finite(floor_y):
				errors.append("No pavement at %s offset %s" % [lot.id, offset])
				continue
			var standing := PhysicsShapeQueryParameters3D.new()
			standing.shape = capsule
			standing.transform = Transform3D(Basis.IDENTITY, Vector3(eye.x, floor_y + 0.94, eye.z))
			if not world.intersect_shape(standing, 1).is_empty():
				errors.append("Blocked approach to %s at offset %s" % [lot.id, offset])
			else:
				clear_positions += 1
		var pane: Vector3 = wall + axes.x * (lot.width * 0.24) + Vector3.UP * 1.70
		var glass_ray := PhysicsRayQueryParameters3D.create(pane + normal * 0.97, pane - normal * 1.25)
		var contact := world.intersect_ray(glass_ray)
		if contact.is_empty() or contact.collider.name != lot.id:
			errors.append("The shop window at %s has lost its collision" % lot.id)
		streamer.warm_at(Vector3(2290, 76, 1340))
		if not _sections(streamer, lot, SITES[lot.id]).is_empty():
			errors.append("Remote merchandise retained at %s" % lot.id)
		streamer.warm_at(viewer)
		if first != _sections(streamer, lot, SITES[lot.id]):
			errors.append("Changed merchandise or placements on return to %s" % lot.id)
	if sites != SITES.size() or totals.shop_fitout_models != 2 * Retail.NAMES.size():
		errors.append("Missing control lot or shop model")
	print("SHOP_WINDOW_CHECK ", JSON.stringify({"rooms": totals.furnished_shop_rooms, "models": totals.shop_fitout_models,
		"sites": sites, "sections": shelves_found, "free_approaches": clear_positions, "errors": errors}))
	city.free()
	quit(0 if errors.is_empty() else 1)


func _sections(streamer: Streaming, lot: Dictionary, tenant: String) -> Dictionary:
	var sections := {}
	var axes := Basis(Vector3.UP, lot.rotation)
	var prefix := "Retail_" + tenant + "_"
	for cell: Streaming.Cell in streamer._live.values():
		var built := 0
		for draw in cell.root.get_children():
			if not draw is MultiMeshInstance3D:
				continue
			var batch: MultiMesh = draw.multimesh
			var recipe: Streaming.Batch = cell.batches[built]
			built += 1
			if not batch.mesh.resource_name.begins_with(prefix):
				continue
			if batch.mesh != recipe.mesh or batch.instance_count != recipe.poses.size() \
					or not is_equal_approx(draw.visibility_range_end, Retail.DISPLAY_DISTANCE):
				errors.append("Incorrect live buffer for " + batch.mesh.resource_name)
			var bounds := batch.mesh.get_aabb()
			if bounds.position.z >= 2.0 or bounds.end.z <= Retail.BACK - 0.5:
				errors.append("Missing front or rear display in " + batch.mesh.resource_name)
			for i in mini(batch.instance_count, recipe.poses.size()):
				# The dummy rendering driver does not retain per-instance GPU transforms.
				var pose := recipe.poses[i]
				if DisplayServer.get_name() != "headless" and not batch.get_instance_transform(i).is_equal_approx(pose):
					errors.append("Incorrect instance pose in " + batch.mesh.resource_name)
				var local: Vector3 = axes.inverse() * (pose.origin - lot.position)
				if absf(local.x) < lot.width * 0.5 and absf(local.z + lot.depth * Buildings.MIDRISE_FOOTPRINT.y * 0.5) < 0.03:
					sections[batch.mesh.resource_name] = pose
	return sections

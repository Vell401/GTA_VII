extends RefCounted

## Survey the live play copy once. A bench or shop can be placed directly
## or mounted as a fitting on a Northspan section. Keep the actual owner so
## an interaction ray can distinguish its own frame from the wall next door.
const Parts := preload("res://scripts/roads/road_parts.gd")


static func for_plan(plan, ids: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var wanted := {}
	for id in ids:
		wanted[id] = true
	for i in plan.objects.size():
		var id: String = plan.objects[i].id
		if wanted.has(id):
			_append(result, plan.node_for("object", i), id, "object.%d" % i)
	for i in plan.layout.pieces.size():
		var section: Dictionary = Parts.PARTS.get(plan.layout.pieces[i].id, {})
		if not section.has("fittings"):
			continue
		var road: Node3D = plan.node_for("road", i)
		if not road:
			continue
		# KitLayout names fittings <id>_<original child index>. A parked
		# vehicle may have moved into the fleet and left a gap in the indices.
		for child in road.get_children():
			var parts := String(child.name).rsplit("_", true, 1)
			if parts.size() == 2 and wanted.has(parts[0]) and parts[1].is_valid_int() and child is Node3D:
				_append(result, child, parts[0], "road.%d.%s" % [i, parts[1]])
	return result


static func _append(result: Array[Dictionary], model: Node3D, id: String, key: String) -> void:
	if is_instance_valid(model) and model.is_inside_tree():
		result.append({"id": id, "owner": model, "pose": model.global_transform, "key": key})


## Compare the actual approach points in 3D. A shop under a flyover is
## further away than its pin on the overhead map would suggest.
static func nearest(places: Array[Dictionary], origin: Vector3) -> Dictionary:
	var best := {}
	var distance := INF
	for place in places:
		if place.has("owner") and (not is_instance_valid(place.owner) or
				not place.owner.is_inside_tree() or place.owner.is_queued_for_deletion()):
			continue
		var approach: Vector3 = place.get("approach", place.point)
		var gap := origin.distance_squared_to(approach)
		if gap < distance:
			best = place
			distance = gap
	return best

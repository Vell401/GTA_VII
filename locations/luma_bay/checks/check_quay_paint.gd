extends SceneTree

const Doc := preload("res://tools/city_editor/document.gd")
const Paint := preload("res://locations/luma_bay/quay_paint.gd")
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _area(layer: Node3D, anchor: Transform3D = Transform3D.IDENTITY) -> float:
	var area := 0.0
	for batch: MeshInstance3D in layer.get_children():
		var mesh := batch.mesh
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		_check(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				and batch.get_child_count() == 0, "Paint has neither shadows nor colliders")
		for i in points.size():
			var p := points[i]
			var expected := anchor * Vector3(uv[i].x, 0, uv[i].y) + Vector3.UP * Paint.LIFT
			_check(expected.distance_to(p) < .001, "Paint coordinates follow the GLB")
			if i % 3 == 0:
				area += (points[i + 2] - p).cross(points[i + 1] - p).y * .5
	return area


func _run() -> void:
	var doc := Doc.new()
	var ground := Node3D.new()
	ground.position.y = -.035
	root.add_child(ground)
	var at := Vector3(128, .135, 128)
	var id := doc.add_object("intermodal_stack", at)
	var slab := doc.add_surface({"style": "concrete", "rect": [100, 100, 156, 156], "y": at.y})
	_check(id == 0 and slab == 0, "Place rack on a slab across four tiles")
	Paint.refresh(ground, doc)
	_check(not ground.has_node("QuayPaint"), "Existing plans keep their finish")
	_check(not Doc._valid_presentation({"quay_markings": "true"}), "Only opt in with a boolean")
	doc.presentation.quay_markings = true
	Paint.refresh(ground, doc)
	var layer := ground.get_node("QuayPaint") as Node3D
	var rect: Rect2 = Paint.STENCILS.intermodal_stack[1]
	var expected := rect.get_area()
	_check(absf(_area(layer, doc.objects[id].pose) - expected) < .005, "Stencil once, including at a cell junction")
	_check(layer.global_position.is_zero_approx(), "No ground-level offset on the painted apron")
	var original := layer.get_child(0)
	doc.add_object("marina_streetlamp", at + Vector3.RIGHT * 18)
	Paint.refresh(ground, doc)
	_check(is_instance_valid(original) and original == layer.get_child(0), "Unrelated edits keep the batch")
	doc.set_transform("object", id, at + Vector3.FORWARD, 39)
	doc.set_object_scale(id, 1.12)
	Paint.refresh(ground, doc)
	var anchor := Doc._render_pose(doc.objects[id])
	_check(absf(_area(layer, anchor) - expected * 1.12 * 1.12) < .01, "Rotate and scale the loading slot")
	doc.set_surface_style(slab, "gravel")
	Paint.refresh(ground, doc)
	_check(layer.get_child_count() == 0, "No ink on loose gravel")
	doc.undo()
	Paint.refresh(ground, doc)
	_check(layer.get_child_count() > 0, "Undo brings the paint back")
	doc.set_transform("object", id, at + Vector3.UP, 39)
	Paint.refresh(ground, doc)
	_check(layer.get_child_count() == 0, "No ink in the air or on a lower apron")
	doc.undo()
	doc.set_transform("object", id, Vector3(100, at.y, 128), 0)
	Paint.refresh(ground, doc)
	var half := _area(layer, Doc._render_pose(doc.objects[id]))
	_check(absf(half - expected * 1.12 * 1.12 * .5) < .01, "Clip to the actual edge")
	doc.remove("object", id)
	Paint.refresh(ground, doc)
	_check(layer.get_child_count() == 0, "No slot after deleting the container row")
	doc.undo()
	Paint.refresh(ground, doc)
	var path := "res://.godot/luma_quay_paint_%s.tscn" % OS.get_process_id()
	_check(doc.export_scene(path) == OK, "Export painted dock")
	var packed := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed:
		var scene := packed.instantiate()
		var baked := scene.get_node_or_null("QuayPaint")
		_check(baked != null and baked.get_script() == null, "Export preserves the paint as plain meshes")
		if baked:
			_check(absf(half - _area(baked, Doc._render_pose(doc.objects[id]))) < .01, "Same limits after reload")
		scene.free()
	else:
		_check(false, "Load the painted dock")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	doc.remove("surface", slab)
	Paint.refresh(ground, doc)
	_check(layer.get_child_count() == 0, "No paint left over a removed yard")
	doc.presentation.quay_markings = false
	Paint.refresh(ground, doc)
	_check(not ground.has_node("QuayPaint"), "Remove the visual layer when disabled")
	ground.free()
	print("QUAY_PAINT_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

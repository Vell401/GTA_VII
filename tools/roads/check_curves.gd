extends SceneTree

const Layout := preload("res://scripts/roads/kit_layout.gd")
const RoadCurve := preload("res://scripts/roads/road_curve.gd")
const Workshop := preload("res://tools/roads/workshop.gd")
const WorkshopScene := preload("res://scenes/road_workshop.tscn")
const Ground := preload("res://scripts/roads/portal_ground.gd")
var errors: Array[String] = []
var probes := 0
var ui: Workshop


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors.append(label)


func click_at(pos: Vector3) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.position = ui.overlay.screen_point(pos)
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	ui.overlay.gui_input.emit(mouse)
	mouse.pressed = false
	ui.overlay.gui_input.emit(mouse)


func _run() -> void:
	ui = WorkshopScene.instantiate()
	root.add_child(ui)
	current_scene = ui
	await process_frame
	await process_frame
	check(ui.layout.ground_openings().size() == 2, "Two portal excavations on the opening plan")
	var fixed := []
	for p in ui.layout.pieces:
		fixed.append(p.id)
	check(fixed.count("drawn") == 3 and fixed.has("stack_interchange"), "Three drawn profiles in real demo")
	var placed: Array[Dictionary] = []
	for record in ui.layout.pieces:
		check(not ui._overlap.conflicts(record.id, record.pose, placed, record.get("curve", {})), "Demo collision: " + Layout.title_for(record))
		placed.append(record)
	await _ui_join()
	await _families()
	await _cut_and_grid()
	_holes()
	print("ROAD_CURVE_CHECK ", JSON.stringify({"profiles": RoadCurve.TEMPLATES.size(), "physical_probes": probes, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _ui_join() -> void:
	ui._new_plan()
	ui.layout.add_piece("avenue_straight_32", Transform3D.IDENTITY)
	ui.layout.add_piece("avenue_straight_32", Transform3D(Basis(Vector3.UP, deg_to_rad(-27)), Vector3(96, 1.5, 23)))
	ui._refresh()
	ui.get_node("%Draw").button_pressed = true
	ui.frame_all()
	await process_frame
	click_at(ui.layout.port_at(0, 1).pose.origin + Vector3.UP * .25)
	click_at(Vector3(61, 0, 2))
	var end: Vector3 = ui.layout.port_at(1, 0).pose.origin
	ui.drawing.motion(ui.overlay.screen_point(end + Vector3.UP * .25))
	check(ui.drawing.step == 2 and ui.overlay.ribbon.size() >= 10, "Live curve preview from actual mouse input")
	if "--capture" in OS.get_cmdline_user_args():
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://.godot/road-kit-qa/" + RenderingServer.get_current_rendering_method() + "/drawing.jpg", .94)
	click_at(end + Vector3.UP * .25)
	check(ui.layout.pieces.size() == 3 and ui.layout.open_ports.size() == 2, "Curve closes both selected sockets including elevation")
	if ui.layout.pieces.size() != 3:
		return
	var curve := Layout.alignment(ui.layout.pieces[2])
	check(is_equal_approx(curve.rise, 1.5) and is_equal_approx(rad_to_deg(curve.b.direction_to(curve.end).angle()), 27), "Target height and 27 degree terminal tangent")
	ui._history(false)
	check(ui.layout.pieces.size() == 2 and ui.layout.open_ports.size() == 4, "Undo freehand road")
	ui._history(true)
	var dir_ := "res://.godot/road-kit-qa/" + RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute(dir_)
	var plan := dir_ + "/freehand.json"
	var scene := dir_ + "/freehand.tscn"
	check(ui.layout.save_plan(plan) == OK, "Save editable control points")
	var restored := Layout.new()
	check(restored.load_plan(plan) == OK and restored.open_ports.size() == 2, "Reload current JSON")
	check(restored.export_scene(scene) == OK, "Pack curved mesh and lighting")
	var packed := ResourceLoader.load(scene, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:
		check(false, "Open exported network")
		return
	var network := packed.instantiate()
	root.add_child(network)
	await physics_frame
	await physics_frame
	var rebuilt := network.get_node("drawn_003")
	check(rebuilt.has_node("Deck") and rebuilt.get_node("Deck").mesh.get_surface_count() >= 5 and rebuilt.has_node("Ports/Port2"), "Rebuilt graded road in actual exported scene")
	var on_bend: Vector3 = restored.pieces[2].pose * curve.frame_at(curve.length * .46).origin
	_probe(network, on_bend, .055, "Exported road solid under bend")
	check(network.has_node("RoadLighting/Fixtures"), "Reopen fixtures with scene")
	network.free()
	var file := FileAccess.open(plan, FileAccess.WRITE)
	file.store_string('{"version":1,"pieces":[{"id":"street_straight_32","at":[0,0,0],"yaw":0}]}')
	file.close()
	check(restored.load_plan(plan) == OK and restored.pieces.size() == 1, "Version 1 still opens")
	file = FileAccess.open(plan, FileAccess.WRITE)
	file.store_string('{"version":2,"pieces":[{"id":"drawn","at":[0,0,0],"yaw":0,"curve":{"profile":"park","a":[1,1]}}]}')
	file.close()
	check(restored.load_plan(plan) != OK and restored.pieces.size() == 1, "Corrupt curve rejected atomically")


func _probe(node: Node3D, at: Vector3, height: float, label: String) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * (height + .45), at + Vector3.UP * (height - .45))
	var hit := node.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y - at.y - height) < .045, label)
	probes += 1


func _families() -> void:
	var index := 0
	for profile: String in RoadCurve.TEMPLATES:
		var data := {"profile": profile, "a": [20, 0], "b": [37, 10], "end": [57, 0, 20], "reverse": profile == "rail"}
		var curve := RoadCurve.new(data)
		check(curve.error.is_empty(), "Valid bend for " + profile)
		var instance := Layout.instantiate_piece("drawn", data)
		instance.position = Vector3(300 + 100 * index, 10, 0)
		root.add_child(instance)
		await physics_frame
		await physics_frame
		for fraction: float in [0.003, .18, .49, .51, .82, .997]:
			var frame := curve.frame_at(curve.length * fraction)
			if profile == "canal":
				for offset: float in [-9.4, 0, 9.4]:
					var sample: Vector3 = instance.transform * frame * Vector3(0, 0, offset)
					_probe(instance, sample, -4.25 if offset == 0 else .15, "Canal bed and both promenades")
				continue
			var foot := profile in ["park", "path"]
			var width := 7.23 if profile in ["rail", "avenue"] else 3.70
			if profile == "alley":
				width = RoadCurve.Parts.PROFILES.alley.x
			for offset: float in [-.75, 0, .75]:
				var transverse := offset * (1.7 if foot else width)
				var at: Vector3 = instance.transform * frame * Vector3(0, 0, transverse)
				_probe(instance, at, .15 if foot else .055 * (1.0 - absf(offset)), profile + " across mesh ring " + str(fraction))
		if profile == "rail":
			check(curve.ports()[0].profile == "avenue_rail_end" and curve.routes()[0].side == 1, "Reversed monorail keeps guideway and poles on opposite sides")
		if profile == "tunnel":
			check(curve.routes()[0].lights.size() >= 4, "Curved bore emits from its deformed fixtures")
		instance.free()
		index += 1
	check(not RoadCurve.new({"profile":"avenue", "a":[0,4], "b":[4,4], "end":[4,0,0]}).error.is_empty(), "Inner kerb fold rejected")
	check(not RoadCurve.new({"profile":"street", "a":[15,0], "b":[30,0], "end":[45,16,0]}).error.is_empty(), "Unsafe vertical grade rejected")


func _holes() -> void:
	var ground := PlaneMesh.new()
	ground.size = Vector2(70, 70)
	var portal := PackedVector2Array([Vector2(-16,-4),Vector2(12,-4),Vector2(12,4),Vector2(-16,4)])
	var mesh := Ground.build([portal], ground)
	var faces := mesh.get_faces()
	var area := 0.0
	for i in range(0, faces.size(), 3):
		var a := Vector2(faces[i].x, faces[i].z)
		var b := Vector2(faces[i + 1].x, faces[i + 1].z)
		var c := Vector2(faces[i + 2].x, faces[i + 2].z)
		area += absf((b - a).cross(c - a)) * .5
		check(not Geometry2D.is_point_in_polygon(Vector2(1,1), PackedVector2Array([a,b,c])), "No ground across tunnel mouth")
	check(is_equal_approx(area, 70.0 * 70 - 28.0 * 8), "Excavation footprint and intact ground")


func _cut_and_grid() -> void:
	var layout := Layout.new()
	var course := {"profile": "street", "a": [25, 0], "b": [52, 4], "end": [78, -5, 6]}
	layout.add_piece("drawn", Transform3D.IDENTITY, course)
	var mesh := Layout.instantiate_piece("drawn", layout.pieces[0].curve)
	root.add_child(mesh)
	await physics_frame
	await physics_frame
	var curve := Layout.alignment(layout.pieces[0])
	var f := curve.frame_at(curve.length * .77)
	var holes := layout.ground_openings()
	var inside := false
	for hole: PackedVector2Array in holes:
		inside = inside or Geometry2D.is_point_in_polygon(Vector2(f.origin.x, f.origin.z), hole)
	check(inside and layout.subsurface_routes().size() == 1, "Open cut follows excavated road and exports")
	var ray := PhysicsRayQueryParameters3D.create(f * Vector3(0, 1, 4), f * Vector3(0, 1, 8))
	check(not mesh.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "Retaining wall has a physical inside face")
	mesh.free()
	ui.drawing.set_active(false)
	ui._new_plan()
	for i in ui.palette.item_count:
		if ui.palette.get_item_metadata(i) == "viaduct_span_32":
			ui._select_row(i)
			break
	check(ui.get_node("%GridHeight").value == 8.0, "Viaduct starts at the upper road datum")
	ui.get_node("%GridHeight").value = 16
	ui.get_node("%GridYaw").value = 31
	ui.place()
	var stored: Transform3D = ui.layout.pieces[0].pose
	check(is_equal_approx(stored.origin.y, 16) and is_equal_approx(rad_to_deg(stored.basis.get_euler().y), 31), "Independent grid placement with 31 degree angle and chosen height")

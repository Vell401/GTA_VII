extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")
const RoadLod := preload("res://scripts/game/session/road_lod.gd")
const Lighting := preload("res://scripts/roads/kit_lighting.gd")

var errors: Array[String] = []
var checks := 0
var doc := Document.new()
var lod := RoadLod.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _refresh() -> void:
	lod.refresh(doc)


func _run() -> void:
	_check_joint_cells()
	var stage := Node3D.new()
	root.add_child(stage)
	doc.layout.pieces.append({"id": "drawn", "pose": Transform3D(Basis.IDENTITY, Vector3(0, 10, 160)),
			"curve": {"profile": "avenue_viaduct", "a": [20, 0], "b": [45, 16], "end": [64, 3, 16], "ground": -10}})
	for i in RoadLod.LARGE_PLAN - 2:
		doc.layout.pieces.append({"id": "avenue_straight_32", "pose": Transform3D(Basis.IDENTITY, Vector3(i * 32, 0, 0))})
	doc.layout.rebuild_ports()
	_check(doc.bind_stage(stage) == OK, "Bind editable road plan")
	doc.changed.connect(_refresh)
	_refresh()
	_check(not doc.node_for("road", 1).has_node("DistantRoad"), "Small plans keep existing meshes")
	_check(doc.add_road("avenue_street_t", Vector3(-24, 0, 0)) == RoadLod.LARGE_PLAN - 1, "Enter large plan")
	var section := doc.node_for("road", 1)
	var near := section.get_node("avenue_straight_32") as MeshInstance3D
	var far := section.get_node("DistantRoad") as MeshInstance3D
	var caster := near.get_node("NearRoadShadows") as MeshInstance3D
	_check(far and caster and far.owner == null and caster.owner == null, "Render-only editor nodes")
	_check(caster.mesh == doc.node_for("road", 2).get_node("avenue_straight_32/NearRoadShadows").mesh,
			"Share fixed shadows across sections")
	_check_shadow(near, caster)
	var palette := far.get_active_material(0) as BaseMaterial3D
	var texture := palette.albedo_texture
	_refresh()
	_check(section.get_node("DistantRoad") == far and palette.albedo_texture == texture,
			"Refresh without new materials preserves GPU resources")
	near.hide()
	_check(not far.visible and not caster.is_visible_in_tree(), "Hide the near mesh, far mesh and shadow together")
	near.show()
	_check(far.visible and caster.is_visible_in_tree(), "Show the complete deck")
	section.hide()
	_check(not far.is_visible_in_tree() and not caster.is_visible_in_tree(), "Parent visibility still controls all passes")
	section.show()
	_check(doc.set_transform("road", 1, Vector3(50, 0, 90), 32) and far.global_transform == near.global_transform
			and caster.global_transform == near.global_transform, "Move and rotate all passes together")
	_check(doc.undo() and doc.redo() and section.get_node("DistantRoad") == far, "A transform keeps the existing LOD pair")
	_check(doc.remove("road", 2) and doc.undo() and doc.redo() and doc.undo()
			and doc.node_for("road", 2).get_node("DistantRoad").mesh == far.mesh,
			"Undo and redo across the size threshold without rebuilding unchanged sections")
	var old_bend := doc.node_for("road", 0).get_node("DistantRoad") as MeshInstance3D
	var curve := Document.Layout.alignment(doc.layout.pieces[0])
	var samples := curve._frames()
	var route: Dictionary = curve.routes()[0]
	route.points[0][0] = 100.0
	_check(is_same(samples, curve._frames()) and curve.routes()[0].points[0][0] == 0.0,
			"Shared local frames, independent route coordinates")
	_check(doc.set_transform("road", 0, Vector3(0, 18, 160), 12) and not is_instance_valid(old_bend),
			"Rebuild a vertically moved bend")
	var raised := Document.Layout.alignment(doc.layout.pieces[0])
	_check(not is_same(samples, raised._frames()) and raised.bounds() != curve.bounds()
			and raised.routes() == curve.routes(), "New ground datum, same local centreline")
	_check(doc.undo() and Document.Layout.alignment(doc.layout.pieces[0]) == curve and doc.redo()
			and Document.Layout.alignment(doc.layout.pieces[0]) == raised, "Undo and redo restore the corresponding curve")
	var bend := doc.node_for("road", 0)
	_check(bend.get_node("DistantRoad").mesh.custom_aabb == bend.get_node("Deck").mesh.get_aabb(),
			"Use the new viaduct footings")
	var network := stage.get_node("EditableCity/RoadLighting") as Lighting
	network._lightmap.display(network, true)
	_check(doc.add_road("avenue_mountain_32", Vector3(20, 0, -180)) >= 0, "Add a new palette after dusk")
	network._lightmap.display(network, true)
	var pool := far.get_node_or_null("DistantRoadLight") as MeshInstance3D
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		var detail := near.get_node("DistantRoadLight") as MeshInstance3D
		_check(not pool and detail.get_node_or_null(detail.visibility_parent) == far,
				"The editor reuses the visible distant mesh for its evening pass")
		var lit := far.material_override
		near.hide()
		_check(not far.visible and not far.material_override, "Hide the entire illuminated section")
		near.show()
		_check(far.visible and far.material_override == lit, "Restore the same evening material")
		pool = far
	_check(palette.albedo_texture != texture and pool.material_override.get_shader_parameter("surface_texture") == palette.albedo_texture,
			"Evening overlays follow the extended palette")
	_check(not caster.has_node("DistantRoadLight"), "No additive light on a shadow-only surface")
	_check_play_copy(near, far, caster)
	_check_export()
	_check(doc.new_empty() == OK and not is_instance_valid(far) and lod._fixed.is_empty()
			and lod._templates.is_empty() and lod._shadows.is_empty(), "Release render data when changing the plan")
	stage.free()
	print("ROAD_EDITOR_LOD ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _check_joint_cells() -> void:
	var layout := Document.Layout.new()
	layout.add_piece("avenue_straight_32", Transform3D(Basis.IDENTITY, Vector3(-32.001, -.001, -.001)))
	layout.add_piece("avenue_straight_32", Transform3D(Basis.IDENTITY, Vector3.ONE * .001))
	_check(layout.joints == [Vector4i(0, 1, 1, 0)] and layout.open_ports.size() == 2,
			"Join within 5 mm across three cell boundaries")
	layout.pieces[1].pose = Transform3D(Basis.IDENTITY, Vector3.ONE * .002)
	layout.rebuild_ports()
	_check(layout.joints.is_empty() and layout.open_ports.size() == 4,
			"Reject an adjacent port outside the spherical tolerance")
	layout.pieces[1].pose = Transform3D(Basis.IDENTITY, Vector3(-31.999, 0, 0))
	layout.add_piece("avenue_straight_32", Transform3D.IDENTITY)
	_check(layout.joints == [Vector4i(1, 1, 2, 0)] and layout.open_ports[1] == layout.port_at(0, 1),
			"Keep cell traversal order when two plugs fit")
	layout.pieces.resize(2)
	var a := Vector3(0, -1e-10, 0)
	var b := Vector3(0, .005, 0)
	layout.pieces[0].pose = Transform3D(Basis.IDENTITY, Vector3.LEFT * 32 + a)
	layout.pieces[1].pose = Transform3D(Basis.IDENTITY, b)
	layout.rebuild_ports()
	_check(layout.joints.size() == int(a.distance_squared_to(b) < .000025),
			"Only the direct distance test decides a rounded 5 mm tie across zero")


func _check_shadow(near: MeshInstance3D, caster: MeshInstance3D) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in near.mesh.get_surface_count():
		var arrays := near.mesh.surface_get_arrays(i)
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
	var merged := caster.mesh.surface_get_arrays(0)
	var exact: bool = points == merged[Mesh.ARRAY_VERTEX]
	for i in normals.size():
		if normals[i].dot(merged[Mesh.ARRAY_NORMAL][i]) < .999:
			exact = false
			break
	_check(exact, "All near shadow positions and normals match the authored mesh")
	RoadLod.set_merged_shadows(doc, false)
	_check(not caster.visible and near.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			"Restore the normal shadow pass for comparison")
	RoadLod.set_merged_shadows(doc, true)
	_check(caster.visible and near.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"Only one close shadow caster")


func _check_play_copy(near: MeshInstance3D, far: MeshInstance3D, caster: MeshInstance3D) -> void:
	var play := Document.new()
	play.layout.pieces = doc.layout.pieces.duplicate(true)
	play.layout.rebuild_ports()
	var stage := Node3D.new()
	root.add_child(stage)
	_check(play.bind_stage(stage) == OK, "Bind play copy")
	RoadLod.new().attach(play, doc)
	var other := play.node_for("road", 1)
	var copy := other.get_node("DistantRoad") as MeshInstance3D
	_check(copy != far and copy.mesh == far.mesh and other.get_node("avenue_straight_32/NearRoadShadows").mesh == caster.mesh,
			"Use independent nodes and the existing fixed GPU resources")
	_check(not copy.material_override and copy.get_active_material(0) == far.mesh.surface_get_material(0),
			"Entering play from dusk does not inherit the editor's light atlas")
	_check(play.node_for("road", 0).get_node("DistantRoad").mesh == doc.node_for("road", 0).get_node("DistantRoad").mesh,
			"Share a prepared curve with the play copy")
	other.get_node("avenue_straight_32").hide()
	_check(not copy.visible and near.visible and far.visible, "Independent visibility after the temporary builder is gone")
	stage.free()


func _check_export() -> void:
	var before := Document.Layout.alignment(doc.layout.pieces[0])
	var folder := "res://.godot/roadopt-preview-%d" % OS.get_process_id()
	var scene := folder + ".tscn"
	var path := folder + ".json"
	_check(doc.export_scene(scene) == OK and doc.save_json(path) == OK, "Export level and editable plan")
	for file in [scene, path]:
		var data := FileAccess.get_file_as_string(file)
		_check(not data.is_empty() and not data.contains("DistantRoad") and not data.contains("NearRoadShadows")
				and not data.contains("road_lod"), "Transient geometry stays out of %s" % file)
	_check(doc.load_json(path) == OK and doc.node_for("road", 0).has_node("DistantRoad"),
			"Loading a plan reattaches the render-only nodes")
	var loaded := Document.Layout.alignment(doc.layout.pieces[0])
	_check(not is_same(before._frames(), loaded._frames()) and before.routes() == loaded.routes()
			and before.bounds() == loaded.bounds(), "Reload recomputes local samples for the restored document")
	for file in [scene, path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

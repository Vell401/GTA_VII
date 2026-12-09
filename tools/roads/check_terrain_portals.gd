extends SceneTree

const Layout := preload("res://scripts/roads/kit_layout.gd")
const StudioGround := preload("res://tools/city_editor/ground.gd")
const Visitor := preload("res://scripts/player/visitor.gd")
var errors: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		push_error(label)


func cast(city: Node3D, at: Vector3, to_y: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at, Vector3(at.x, to_y, at.z))
	return city.get_world_3d().direct_space_state.intersect_ray(ray)


func _run() -> void:
	var city := Node3D.new()
	root.add_child(city)
	var site := Node3D.new()
	site.transform = Transform3D(Basis(Vector3.UP, .47 + PI), Vector3(-505, 2.5, -210))
	city.add_child(site)
	var source := Layout.new()
	source.add_piece("street_tunnel_portal", Transform3D.IDENTITY)
	source.add_piece("street_tunnel_straight_32", Layout.snap("street_tunnel_straight_32", 0, source.port_at(0, 1)))
	var scene := "res://.godot/road-kit-qa/terrain-test.tscn"
	DirAccess.make_dir_recursive_absolute(scene.get_base_dir())
	var save_error := source.export_scene(scene)
	check(save_error == OK, "Save portal excavation with network")
	var packed := ResourceLoader.load(scene, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene if save_error == OK else null
	check(packed != null, "Reopen exported network")
	if not packed:
		quit(1)
		return
	var network := packed.instantiate() as Node3D
	site.add_child(network)
	check(network.is_in_group(&"road_terrain_network") and network.get_meta(&"terrain_cutouts_xz", []) == source.ground_openings()
			and network.get_meta(&"subsurface_routes", []) == source.subsurface_routes(), "Export preserves the excavation and bore in network coordinates")
	var ground := StudioGround.new()
	site.add_child(ground)
	ground.refresh(source)
	await physics_frame
	await physics_frame
	var transform_ := network.global_transform
	var p := transform_ * Vector3(68, 0, 1.77)
	var deck := cast(city, p + Vector3.UP * 14, p.y - 12)
	var reference := cast(city, transform_ * Vector3(68, 14, 11), p.y - 12)
	check(not deck.is_empty() and network.is_ancestor_of(deck.collider), "Visual and physical terrain cut at rotated portal")
	check(not reference.is_empty() and ground.is_ancestor_of(reference.collider), "Ground remains directly outside excavation")
	var deep := transform_ * Vector3(137, -8, 1.5)
	var floor_hit := cast(city, deep + Vector3.UP * 1.65, deep.y - 1)
	check(not floor_hit.is_empty() and network.is_ancestor_of(floor_hit.collider)
			and absf(floor_hit.position.y - deep.y) < .06, "Exported bore floor is eight metres below road level")
	var roof := cast(city, deep + Vector3.UP * 28, deep.y)
	check(not roof.is_empty() and ground.is_ancestor_of(roof.collider)
			and absf(roof.position.y - ground.global_position.y) < .02, "Ground remains over the enclosed bore")
	var player := Visitor.new()
	player.minimum_flight_y = deep.y - 2
	player.minimum_landing_y = deep.y - 2
	city.add_child(player)
	player.reveal(deep + Vector3.UP * 1.5, deep + transform_.basis.x * 10)
	var land := InputEventKey.new()
	land.physical_keycode = KEY_F
	land.pressed = true
	player._unhandled_input(land)
	for i in 12:
		await physics_frame
	check(not player.flying and player.is_on_floor() and player.global_position.distance_to(deep) < .5,
			"Visitor lands on the tunnel floor below sea level")
	print("ROAD_CITY_PORTAL_CHECK ", JSON.stringify({"floor": deep.y, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

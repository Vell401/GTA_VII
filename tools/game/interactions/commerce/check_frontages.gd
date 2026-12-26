extends SceneTree

const Frontages := preload("res://scripts/game/interactions/commerce/frontages.gd")
const Terminal := preload("res://scripts/game/interactions/commerce/terminal.gd")
const Street := preload("res://scripts/game/interactions/street_objects.gd")
const Marea := preload("res://scripts/game/session/marea.gd")
const Document := Marea.Document
const PLAN_SHOPS := ["alameda_mercado", "arena_surf_club", "lirio_atelier", "rosal_courtyard",
		"huerta_fruit_stall", "sol_gelato", "rivet_toolroom"]
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _run() -> void:
	var marea := Document.new()
	Marea.build(marea)
	await _survey(marea, true)
	var custom := Document.new()
	custom.layout.add_piece("street_retail_64", Transform3D(Basis(Vector3.UP, .45), Vector3(231, 0, -70)))
	if Street.Parts.PARTS.has("avenue_retail_64"):
		custom.layout.add_piece("avenue_retail_64", Transform3D(Basis(Vector3.UP, -.25), Vector3(84, 0, -90)))
	for id in ["paloma_coffee_cart", "nautilus_book_cart", "bayglass_flower_stand",
			"ocean_ticket_kiosk", "citrus_market"]:
		var x := 85.0 + custom.objects.size() * 14.0
		custom.objects.append({"id": id, "pose": Transform3D(Basis(Vector3.UP, -.96), Vector3(x, 0, 68)),
				"scale": 1.15 if id == "nautilus_book_cart" else 1.0})
	for i in PLAN_SHOPS.size():
		var pose := Transform3D(Basis(Vector3.UP, -.82 + i * .5), Vector3(187 + 31 * i, 0, 68))
		custom.objects.append({"id": PLAN_SHOPS[i], "pose": pose})
	await _survey(custom, false)
	print("SHOP_FRONTAGE_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _survey(plan: Document, campaign: bool) -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	if not campaign:
		var ground := StaticBody3D.new()
		var slab := CollisionShape3D.new()
		slab.shape = WorldBoundaryShape3D.new()
		ground.add_child(slab)
		stage.add_child(ground)
	_check(plan.bind_stage(stage) == OK, "Bind stage")
	await physics_frame
	var snapshot := plan.objects.duplicate(true)
	var items := Street.for_plan(plan, Frontages.DOORS.keys())
	_check(items.size() >= 20 if campaign else items.size() == 4 + PLAN_SHOPS.size() + 3 * plan.layout.pieces.size(),
			"Count placed and streetside shops")
	var home := Vector3.ZERO
	for row in plan.objects:
		if row.id == "mesa_suntrail":
			home = row.pose.origin
	var atm := Terminal.install(stage, items, home)
	_check(not atm.is_empty(), "Mount one ATM outside Citrus")
	_check(plan.objects == snapshot and not plan.dirty, "Plan is unmodified")
	await physics_frame
	var space := stage.get_world_3d().direct_space_state
	if not atm.is_empty():
		print("ATM position ", atm.owner.global_position, " screen ", atm.point, " approach ", atm.approach)
		_approach(space, atm)
		_check(atm.owner.find_children("*", "Label3D", true, false).size() >= 3, "ATM signage")
		var ray := PhysicsRayQueryParameters3D.create(atm.approach + Vector3.UP * 1.65,
				atm.point - atm.front * .4, 1)
		var hit := space.intersect_ray(ray)
		_check(not hit.is_empty() and atm.owner.is_ancestor_of(hit.collider), "ATM has a physical cabinet")
	var found := {}
	var keys := {}
	for item in items:
		var shop := Frontages.shop(item)
		_check(not keys.has(shop.id) and shop.front.is_normalized(), "Unique " + shop.id)
		keys[shop.id] = true
		found[shop.model] = true
		_approach(space, shop)
	if campaign:
		for id: String in Frontages.DOORS:
			if id not in PLAN_SHOPS and not id.ends_with("_cart") and not id.ends_with("_stand"):
				_check(found.has(id), "Playable district includes " + id)
	else:
		for id in PLAN_SHOPS:
			_check(found.has(id), "User plan includes " + id)
		_check(found.has("side_b_records") and found.has("sienna_tailor") and found.has("seafoam_cycles"),
				"Live Northspan fittings")
		_check(plan.node_for("object", 3).find_children("*", "Label3D", true, false).is_empty(),
				"No ATM on the transport kiosk")
		_check(Terminal.install(stage, items, home).is_empty(), "Keep occupied site clear")
	stage.free()


func _approach(space: PhysicsDirectSpaceState3D, target: Dictionary) -> void:
	var at: Vector3 = target.approach
	var name := "%s %s at %s" % [target.id, target.title, at]
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * .42,
			at - Vector3.UP * .32, 1))
	_check(not ground.is_empty() and ground.normal.y > .85, "Footing " + name)
	if ground.is_empty():
		return
	var capsule := CapsuleShape3D.new()
	capsule.radius = .36
	capsule.height = 1.8
	var room := PhysicsShapeQueryParameters3D.new()
	room.collision_mask = 3
	room.shape = capsule
	room.transform = Transform3D(Basis.IDENTITY, ground.position + Vector3.UP * .94)
	_check(space.intersect_shape(room, 1).is_empty(), "Walk-up " + name)
	var sight := PhysicsRayQueryParameters3D.create(ground.position + Vector3.UP * 1.65,
			target.point + target.front * .06, 3)
	var hit := space.intersect_ray(sight)
	_check(hit.is_empty(), "Front visible from player " + name)

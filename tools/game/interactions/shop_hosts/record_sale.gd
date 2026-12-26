extends "res://tools/game/interactions/shop_hosts/check_hosts.gd"

## --fixed-fps 60 --script res://tools/game/interactions/shop_hosts/record_sale.gd
## -- --model=citrus_market --capture [--evening] [--proof]
## Five seconds of real shop input. Save every other tick for 30 fps,
## or just the checkpoints with --proof. Headless checks the same events.
const TICKS := 300
const GREET := 24
const SELECT := 92
const REVIEW := 126
const PAY := 172
const PROOF := [0, 38, 56, 100, 146, 182, 198, 208, 228, 276]
const PRODUCTS := {
	"citrus_market": "juice", "manta_diner": "coffee", "paper_nautilus": "guide",
	"sienna_tailor": "wardrobe", "sunset_laundrette": "coffee", "bayglass_florist": "bouquet",
	"poppy_surf": "binoculars", "redwood_corner": "croissant", "seafoam_cycles": "water",
	"dawn_petrol": "guide", "tidal_fishmarket": "lemonade", "side_b_records": "guide",
	Counters.CART: "coffee",
}


func _initialize() -> void:
	_record_sale.call_deferred()


func _record_sale() -> void:
	var args := OS.get_cmdline_user_args()
	var model := "citrus_market"
	for arg in args:
		if arg.begins_with("--model="):
			model = arg.trim_prefix("--model=")
	if not _check(model in PRODUCTS, "Unknown counter " + model):
		quit(1)
		return
	var headless := DisplayServer.get_name() == "headless"
	var proof := "--proof" in args
	var renderer := RenderingServer.get_current_rendering_method()
	evening = "--evening" in args
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if headless:
		root.size = Vector2i(1280, 720)
	if not headless and "--capture" in args:
		capture = "res://.godot/interactions-26/capture/shop-sale-%s-%s-%s-%dx%d%s" % [
				model, "evening" if evening else "day", renderer, root.size.x, root.size.y,
				"-proof" if proof else ""]
		if not _check(DirAccess.make_dir_recursive_absolute(capture) == OK, "Create capture folder"):
			quit(1)
			return
	var plan: Session.Document
	if model == Counters.CART:
		plan = Session.Document.new()
		plan.new_starter()
		plan.objects.append({"id": model,
				"pose": Transform3D(Basis(Vector3.UP, .58), Vector3(-38., .14, 14.4))})
	if _start(plan):
		game.player.set_process_unhandled_input(false)
		if game.outing:
			_check(game.outing.store.pay_shift("first_run", "courier", 18) == OK, "Fund the isolated sale")
		if errors.is_empty():
			await _sequence(_target(model), proof)
		game.free()
	await preload("res://tools/game/finish_audio.gd").drain(self)
	print("SHOP_SALE_CHECK ", JSON.stringify({"model": model, "checks": checks, "errors": errors,
			"ticks": TICKS, "renderer": renderer, "size": str(root.size), "folder": capture}))
	quit(0 if errors.is_empty() else 1)


func _sequence(shop: Dictionary, proof: bool) -> void:
	if not _check(not shop.is_empty(), "Counter present in this play copy"):
		return
	if not game.player.first_person:
		game.player.toggle_view()
	var door: Vector3 = shop.point
	door.y = shop.approach.y
	var start: Vector3 = shop.approach.lerp(door, .40)
	var chest: Vector3 = shop.owner.global_transform * Counters.MARKS[shop.model][0] + Vector3.UP * 1.25
	game.player.spawn_at(start + Vector3.UP * .25, shop.point.lerp(chest, .65))
	await _ticks(48)
	var hosts := commerce._hosts
	if not _check(game.interactions.current.get("id") == shop.id and hosts.active.has(shop.id),
			"The clerk and E prompt are present before the take"):
		return
	print("SHOP_SALE_CAMERA ", RenderingServer.get_video_adapter_name(), " warmup_frames=48 fps=30 eye=",
			game.player.camera.global_position, " feet=", game.player.global_position, " target=", shop.id)
	var clerk := hosts.active[shop.id]
	var first := Engine.get_physics_frames()
	var product: String = PRODUCTS[shop.model]
	var price := 0
	for tick in TICKS:
		match tick:
			GREET:
				_tap(KEY_E)
				_check(paused and menu.visible and hosts.serving == shop.id, "E opens this counter")
			SELECT:
				var item := _choose(product)
				price = item.get("price", 0)
			REVIEW:
				if price:
					_tap(KEY_ENTER)
					_check(menu.page == Menu.Page.CONFIRM and clerk.thanks == Clerk.DONE,
							"Review the price before handing anything over")
			PAY:
				_tap(KEY_ENTER)
				_check(not paused and hosts.serving.is_empty(), "Return to the street")
				if game.outing:
					_check(price > 0 and game.outing.store.balance() == 18 - price, "One paid receipt")
			PAY + 32:
				_check(clerk.thanks > .4 and clerk.thanks < .7 and clerk.person.smile > .4,
						"The clerk smiles and reaches out")
		if not errors.is_empty():
			return
		await process_frame
		if not capture.is_empty() and (tick in PROOF if proof else tick % 2 == 0):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if not _check(image and image.save_png(capture.path_join("%04d.png" % (tick / 2))) == OK,
					"Save frame " + str(tick)):
				return
		await physics_frame
	_check(Engine.get_physics_frames() - first == TICKS, "Run at fixed 60 fps")
	_check(clerk.thanks == Clerk.DONE, "The seller finishes the gesture")

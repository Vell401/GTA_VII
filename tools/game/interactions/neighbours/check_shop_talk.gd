extends "res://tools/game/interactions/commerce/check_orders.gd"

const Slot := preload("res://tools/game/interactions/session_slot.gd")
const Talk := preload("res://scripts/game/interactions/neighbours/shop_talk.gd")
const TIP := "neighbour.tip"


func _initialize() -> void:
	_run.call_deferred(_counters, _preview, "SHOP_TALK_CHECK", "shop-talk")


func _start(plan: Session.Document, _expect_bank := true) -> bool:
	game = Session.new()
	Slot.isolate(game)
	root.add_child(game)
	if not _check(game.start(plan, evening) == OK, "Open isolated game"):
		game.free()
		return false
	root.focus_exited.disconnect(game._focus_lost)
	commerce = game.interactions.inventory_provider()
	menu = game.interactions.menu
	return true


func _no_tip() -> bool:
	return menu._actions.all(func(item): return item.id != TIP)


func _counters() -> void:
	var store := game.outing.store
	var map := game.ui.minimap
	var nav := map.navigation
	if not await _take(Shifts.BREAKFAST) or not await _collect():
		return
	var customer := _counter(_marker(Shifts.BREAKFAST))
	_check(not commerce.subtitle(customer).contains("завтрак"), "Do not thank a courier for an unfinished order")
	if not await _finish(Shifts.BREAKFAST):
		return
	var press := _marker(Shifts.PRESS)
	var paper := _counter(press)
	var old := Vector2(-74., 8.)
	var task := Vector3(20, .15, -12)
	map.set_objective(task, "Test")
	map.set_waypoint(old)
	if not await _visit(customer.model, customer):
		return
	var thanks := menu._subtitle.text
	_check(thanks.contains("завтрак") and thanks.contains(press.title), "The paying customer recommends the actual publisher")
	var tip := _choose(TIP)
	if tip.is_empty():
		return
	_check(tip.to == press.approach and tip.has("confirm"), "Use the real approach and protect the old pin")
	await _shot("01-breakfast")
	_tap(KEY_ENTER)
	_check(menu.visible and nav.manual() == old, "Wait for explicit confirmation")
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	if not await _visit(customer.model, customer):
		return
	_check(menu._subtitle.text != thanks, "Vary the reply on a later visit")
	var before := store.history()
	_choose(TIP)
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(nav.objective == task and nav.waypoint_title == press.title and store.history() == before,
			"A recommendation leaves the episode and receipts intact")
	map.clear_objective()
	_check(nav.goal == press.approach and not nav.on_shift, "Choose directions, not an automatic assignment")
	_other_branch(customer, "завтрак")
	if not await _take(Shifts.PRESS):
		return
	var active := nav.shift
	_check(not commerce.perform(customer, tip, 0).ok and nav.shift == active, "Reject an old offer during a shift")
	var address: String = store.shift_state().active.stops[1]
	var subject := _address(address)
	if not _check(not subject.is_empty(), "Resolve the exact branch of the sign"):
		return
	if not await _shoot() or not await _finish(Shifts.PRESS) or not await _visit(paper.model, paper):
		return
	var goods: Array = Talk.SOUVENIRS[subject.model]
	_check(menu._subtitle.text.contains(subject.title) and menu._subtitle.text.contains(goods[1]) and
			Provider.Goods.sold_by(subject.model, goods[0]), "Name the photographed shop and an actual product")
	var destination := _choose(TIP)
	if destination.is_empty():
		return
	await _shot("02-press")
	_tap(KEY_ENTER)
	if menu.visible:
		_tap(KEY_ENTER)
	_check(nav.goal == subject.approach and nav.waypoint_title == subject.title, "Go to the shop, not the camera position")
	subject.owner.hide()
	_check(not commerce.perform(paper, destination, 0).ok, "Do not offer a shop which has disappeared")
	subject.owner.show()
	var restored := Talk.new(game, game.interactions)
	_check(restored.remark(paper).contains(subject.title), "A new clerk view reconstructs the conversation from paid receipts")
	await _flowers()
	await _wardrobe()


func _address(key: String) -> Dictionary:
	for shop: Dictionary in game.interactions.targets("Магазин"):
		if Shifts.address(shop.model, shop.owner.global_position) == key:
			return shop
	return {}


func _other_branch(source: Dictionary, text: String) -> void:
	for shop: Dictionary in game.interactions.targets("Магазин"):
		if shop.model == source.model and shop.id != source.id:
			_check(not commerce.subtitle(shop).contains(text), "No borrowed memory at another " + source.title)


func _flowers() -> void:
	var shop := _target("bayglass_florist")
	if not await _visit(shop.model, shop):
		return
	_choose("bouquet")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	_check(commerce.has_bouquet() and not commerce.subtitle(shop).contains("пионы"),
			"Buying flowers does not imply they have been given")
	var person := game.district.motion._contacts.promenade.walkers[0]
	_check(commerce.give_bouquet(commerce.gift_receipt(), "walker_%08x" % person.variant_key).ok,
			"Hand over one paid bouquet")
	if not await _visit(shop.model, shop):
		return
	_check(menu._subtitle.text.contains("пионы") and not _no_tip(), "The seller asks about this gift")
	_other_branch(shop, "пионы")
	await _shot("03-bayglass")
	_tap(KEY_ESCAPE)


func _wardrobe() -> void:
	if not await _visit("sunset_laundrette"):
		return
	_choose("wardrobe")
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	var original := game.player.get_outfit()
	_tap(KEY_I)
	_choose("save")
	_tap(KEY_ENTER)
	_tap(KEY_C)
	if not await _visit("sunset_laundrette"):
		return
	var store := game.outing.store
	var history := store.history()
	_check(game.player.get_outfit() != original and menu._subtitle.text.contains("чехле"),
			"Offer to unpack only an owned favourite")
	_choose(TIP)
	await _shot("04-favourite")
	_tap(KEY_ENTER)
	_check(not paused and game.player.get_outfit() == original and store.history() == history,
			"Wear the saved outfit without another charge")


func _preview() -> void:
	var doc := Session.Document.new()
	doc.new_starter()
	if not _start(doc):
		return
	if await _take(Shifts.BREAKFAST) and await _collect():
		var destination := _counter(_marker(Shifts.BREAKFAST))
		if await _finish(Shifts.BREAKFAST) and await _visit(destination.model, destination):
			_check(_no_tip() and not menu._subtitle.text.contains("завтрак"), "Practice is not campaign history")
	_check(not DirAccess.dir_exists_absolute(game.campaign_directory), "No free-plan slot or wardrobe writes")
	game.free()

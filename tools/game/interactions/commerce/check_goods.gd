extends SceneTree

const Store := preload("res://scripts/game/campaign/store.gd")
const Frontages := preload("res://scripts/game/interactions/commerce/frontages.gd")
const Goods := Store.Goods
var folder := "res://.godot/interactions-26/goods-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var errors: Array[String] = []


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _initialize() -> void:
	_catalog()
	_cart()
	_stands()
	_ceramics()
	_style()
	_evidence()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("GOODS_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)


func _catalog() -> void:
	var found := {}
	_check(Frontages.DOORS.size() == Goods.STOCK.size(), "Match assortment to entrances")
	for shop: String in Frontages.DOORS:
		var stock: Array = Goods.STOCK.get(shop, [])
		_check(not stock.is_empty(), "Missing shop " + shop)
		for id: String in stock:
			var offer: Dictionary = Goods.PRODUCTS[id]
			_check(offer.price is int and (offer.price > 0 or id == "sample") and not offer.title.is_empty()
					and (offer.get("seconds", 0) > 0 or not offer.get("detail", "").is_empty()), "Offer " + id)
			found[id] = true
	_check(found.size() == Goods.PRODUCTS.size(), "All goods available somewhere")


func _cart() -> void:
	var store := Store.new()
	_check(store.open("market", "solo", folder) == OK and store.bag().owned.is_empty(), "Empty backpack")
	_check(store.purchase("cash", "citrus_market", "juice") != OK and store.history().is_empty(),
			"No money, no order")
	_check(store.purchase("try", "citrus_market", "sample") == OK and store.balance() == 0
			and store.purchase("try", "citrus_market", "sample") == OK and store.history().size() == 1
			and store.purchase("again", "citrus_market", "sample") != OK
			and store.bag().samples.has("citrus_market"), "One tasting per vendor, no debit")
	_check(store.pay_shift("day", "courier", 50) == OK and store.save_checkpoint({"id": "side_b", "step": 2}) == OK,
			"Continue an outing")
	_check(store.purchase("bogus", "bayglass_florist", "juice") != OK
			and store.purchase("bogus", "citrus_market", "none") != OK
			and store.give_bouquet("bogus", "walker_1") != OK and store.remember_outfit("bogus", 1) != OK
			and store.balance() == 50, "Reject unknown offers or missing belongings")
	_check(store.purchase("cash", "citrus_market", "juice") == OK and store.balance() == 47
			and store.purchase("cash", "citrus_market", "juice") == OK
			and store.purchase("cash", "citrus_market", "fruit") != OK and store.balance() == 47
			and store.bag().owned.is_empty(), "A single immediate snack")
	_check(store.bank_transfer("atm", 30, true) == OK and store.transfer("safe", 10, true) == OK
			and store.purchase("map", "paper_nautilus", "guide") != OK and store.balance() == 7
			and store.vault() == 10 and store.bank_balance() == 30, "Only cash is available at the counter")
	_check(store.bank_transfer("get", 30, false) == OK and store.purchase("map", "paper_nautilus", "guide") == OK
			and store.purchase("copy", "dawn_petrol", "guide") != OK and store.balance() == 29,
			"Unique reusable product across shops")
	_check(store.purchase("dress", "sienna_tailor", "wardrobe") == OK
			and store.remember_outfit("bad", 4) != OK and store.remember_outfit("look", 2) == OK
			and store.balance() == 17, "Save an owned outfit")
	_check(store.purchase("flowers", "bayglass_flower_stand", "bouquet") == OK
			and store.give_bouquet("invalid", "../") != OK and store.bag().owned.has("bouquet"),
			"Reject an invalid recipient")
	_check(store.give_bouquet("gift", "walker_1") == OK and store.give_bouquet("gift", "walker_2") != OK
			and not store.bag().owned.has("bouquet") and store.balance() == 8,
			"Each handover consumes one bouquet")
	store.bag().owned.clear()
	_check(store.bag().owned.has("wardrobe") and store.bag().owned.has("guide"), "Independent snapshot")
	_check(store.open("market", "guest", folder) == OK and store.bag() == Goods.empty_bag()
			and store.give_bouquet("gift", "walker_1") != OK, "Inventory is personal")
	_check(store.open("market", "solo", folder) == OK and store.bag().outfit == 2
			and store.checkpoint().step == 2 and store.bag().owned.has("guide")
			and not store.bag().owned.has("bouquet") and store.bag().samples.has("citrus_market")
			and store.remember_outfit("look", 2) == OK and store.purchase("cash", "citrus_market", "juice") == OK
			and store.balance() == 8, "Orders and progress survive reload")
	_check(store.transfer("withdraw", 1, false) == OK and store.purchase("next", "bayglass_florist", "bouquet") == OK
			and store.give_bouquet("gift", "walker_1") == OK and store.bag().owned.has("bouquet")
			and store.balance() == 0, "Late acknowledgement does not consume another bouquet")
	var other := Store.new()
	other.open("market", "solo", folder)
	_check(store.give_bouquet("two", "walker_2") == OK and other.give_bouquet("three", "walker_3") == ERR_BUSY
			and other.bag().owned.has("bouquet"), "Failed write leaves local ownership untouched")
	_check(store.open("new", "solo", folder) == OK and store.bag() == Goods.empty_bag(),
			"Inventory is scoped to the campaign")


func _stands() -> void:
	var store := Store.new()
	var fruit := "huerta_fruit_stall"
	var ice := "sol_gelato"
	_check(store.open("promenade", "solo", folder) == OK and store.pay_shift("day", "courier", 32) == OK,
			"Start a walk with cash")
	_check(store.purchase("wrong", fruit, "gelato") != OK and store.purchase("wrong", ice, "apple") != OK,
			"Each cart honours its own selection")
	var tags := {"orange": 2, "strawberry": 4, "apple": 3, "lemon": 2, "pineapple": 5, "mango": 3,
			"gelato": 3, "gelato_double": 5}
	var cash := 32
	for product: String in tags:
		var vendor := ice if product.begins_with("gelato") else fruit
		cash -= int(tags[product])
		_check(store.purchase("order_" + product, vendor, product) == OK and store.balance() == cash,
				"Match the price displayed on the stand for " + product)
	_check(store.open("promenade", "solo", folder) == OK and store.balance() == 5
			and store.bag().owned.is_empty(), "Snacks leave no inventory items after reload")


func _ceramics() -> void:
	var store := Store.new()
	_check(store.open("ceramics", "solo", folder) == OK and store.pay_shift("day", "courier", 32) == OK
			and store.transfer("safe", 10, true) == OK, "Set aside the family's money")
	_check(store.purchase("sale", "lirio_atelier", "mug") == OK and store.balance() == 12
			and store.vault() == 10 and store.bag().owned.has("mug"), "One mug paid in cash")
	_check(store.open("ceramics", "solo", folder) == OK and store.bag().owned.has("mug")
			and store.purchase("sale", "lirio_atelier", "mug") == OK
			and store.purchase("copy", "manta_diner", "mug") != OK
			and store.balance() == 12 and store.vault() == 10, "Reopen without a second mug or charge")


func _style() -> void:
	var store := Store.new()
	store.open("style", "solo", folder)
	store.pay_shift("day", "courier", 12)
	store.purchase("bag", "sienna_tailor", "wardrobe")
	var original := {"look": 6, "shape": 1, "haircut": 3, "jacket": 9, "trousers": 2}
	var style := original.duplicate()
	_check(store.remember_outfit("fit", 0, style) == OK, "Custom look")
	style.look = 8
	store.bag().style.shape = 3
	_check(store.open("style", "solo", folder) == OK and store.bag().outfit == 0 and store.bag().style == original
			and store.remember_outfit("fit", 0, original) == OK and store.remember_outfit("fit", 0, style) != OK,
			"Restore independent swatches and deduplicate")
	for invalid in [{"look": "file"}, {"look": []}, {"look": 6, "haircut": 2.5}, {"shape": 1}, {"look": -1}]:
		_check(store.remember_outfit("invalid", 0, invalid) != OK and store.bag().style == original,
				"Reject malformed look " + str(invalid))
	_check(store.remember_outfit("quick", 2) == OK and store.bag().style.is_empty() and store.bag().outfit == 2,
			"Quick-change only slots remain valid")


func _evidence() -> void:
	var store := Store.new()
	store.open("proof", "solo", folder)
	store.pay_shift("paid", "courier", 50)
	store.purchase("guide", "paper_nautilus", "guide")
	var path := folder.path_join("slot-proof.json")
	var bytes := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path + ".bak")
	for corruption in [{"amount": 1}, {"shop": "citrus_market"}, {"product": false}, {"product": "sample"},
			{"kind": "gift", "amount": 0, "recipient": "walker"}, {"kind": "outfit", "amount": 0, "outfit": 1}]:
		var data: Dictionary = JSON.parse_string(bytes)
		data.events[-1].merge(corruption, true)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		_check(store.open("proof", "solo", folder) != OK and not store.ready and store.bag() == Goods.empty_bag(),
				"Reject inconsistent receipt " + str(corruption))

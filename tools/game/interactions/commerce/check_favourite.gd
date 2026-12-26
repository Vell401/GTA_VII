extends SceneTree

const Store := preload("res://scripts/game/campaign/store.gd")
const Styles := preload("res://scripts/life/style_book.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Equipment := preload("res://scripts/game/interactions/commerce/equipment.gd")

class Fixture extends Node:
	var player: Player

var folder := "res://.godot/interactions-26/favourite-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var scene := Fixture.new()
var errors: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors.append(message)
		push_error(message)


func _reload_avatar(look: Dictionary) -> void:
	if is_instance_valid(scene.player):
		scene.player.free()
	scene.player = Player.new()
	scene.add_child(scene.player)
	scene.player._avatar.apply_style(look)


func _run() -> void:
	root.add_child(scene)
	var profile := folder.path_join("profile.json")
	var store := Store.new()
	store.open("solo", "local", folder)
	store.pay_shift("help", "courier", 12)
	_check(store.purchase("cover", "sienna_tailor", "wardrobe") == OK, "Buy cover")
	var rng := RandomNumberGenerator.new()
	rng.seed = 265
	var studio := Styles.new()
	studio.restore(profile)
	for slot in Styles.SLOTS:
		var draft := Styles.fresh(Styles.ORDER[(slot + 6) % Styles.ORDER.size()])
		Styles.randomize_style(draft, rng)
		_check(studio.save(slot, draft) == OK, "Independent fitting room slot %d" % slot)
	var stamp := FileAccess.get_sha256(profile)
	var saved_slots := studio.slots.duplicate(true)
	var gear := Equipment.new(scene)
	var looks: Array[Dictionary] = []
	for model: int in Styles.ORDER:
		var custom := Styles.fresh(model)
		Styles.randomize_style(custom, rng)
		looks.append({"name": Styles.TITLES[model], "data": custom})
	# The second page holds complete profiles. Keep their exact colours,
	# face and haircut when the favourite is loaded from the campaign.
	for i in Styles.RESIDENTS.size():
		var resident := Styles.resident(i)
		_check(not resident.is_empty() and Styles.resident_index(resident) == i, "Decode resident %d" % i)
		looks.append({"name": Styles.RESIDENTS[i][0], "data": resident})
	for look in looks:
		_reload_avatar(look.data)
		var choice := scene.player.get_outfit()
		_check(gear.style() == look.data, "Wear the original swatches for " + look.name)
		var tx := store.next_transaction_id("outfit")
		_check(store.remember_outfit(tx, choice, gear.style()) == OK, "Save " + look.name)
		_reload_avatar(studio.restore(profile))
		_check(store.open("solo", "local", folder) == OK, "Reload campaign")
		gear.restore(store.bag())
		_check(scene.player.get_outfit() == choice and gear.style() == look.data
				and store.remember_outfit(tx, choice, look.data) == OK, "Restore " + look.name)
		_check(FileAccess.get_sha256(profile) == stamp and studio.slots == saved_slots,
				"Do not alter personal slots")
	for index in Styles.HERO_CUTS.size():
		_check(store.remember_outfit(store.next_transaction_id("outfit"), index) == OK
				and store.open("solo", "local", folder) == OK, "Reload original index %d" % index)
		_reload_avatar(studio.restore(profile))
		gear.restore(store.bag())
		_check(scene.player.get_outfit() == index and store.balance() == 0,
				"Original quick-change selection %d" % index)
	scene.free()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("FAVOURITE_CHECK ", JSON.stringify({"models": Styles.ORDER.size(), "residents": Styles.RESIDENTS.size(),
			"slots": Styles.SLOTS, "checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

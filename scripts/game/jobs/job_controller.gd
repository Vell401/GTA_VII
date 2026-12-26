extends RefCounted

## Owns the current solo episode for a single play session. Neither the editor
## document nor its route data is ever used to store player progress.
signal close_book(show_map: bool)

const Jobs := preload("res://scripts/game/jobs/jobs.gd")
const Store := preload("res://scripts/game/campaign/store.gd")
const Book := preload("res://scripts/game/jobs/job_book.gd")
const HUD := preload("res://scripts/game/jobs/job_hud.gd")
const Patrol := preload("res://scripts/game/jobs/patrol.gd")
const Record := preload("res://scripts/game/jobs/record_music.gd")
const Contacts := preload("res://scripts/game/jobs/contacts.gd")
const Case := preload("res://assets/streetscape/concert_reel_case.glb")
const Posters := preload("res://assets/streetscape/solstice_posters.glb")
const District := preload("res://scripts/game/session/district.gd")
const Overlay := preload("res://scripts/game/session/overlay.gd")
const Player := District.Player

var store := Store.new()
var jobs := Jobs.new()
var book := Book.new()
var hud := HUD.new()
var patrol: Patrol
var state := {}
var _district: District
var _ui: Overlay
var _player: Player
var _base: Node3D
var _door: Vector3
var _contacts: Contacts
var _case: Node3D
var _posters: Node3D
var _unavailable := ""
var _tracking_offer := false
var _hud_elapsed := 0.0


func start(district: District, ui: Overlay, player: Player, folder: String) -> void:
	_district = district
	_ui = ui
	_player = player
	_base = district.find_car("mesa_suntrail")
	if _base:
		_door = _base.to_local(district.home.origin)
	ui._root.add_child(hud)
	hud.bind(player.camera)
	ui._root.add_child(book)
	book.command.connect(_command)
	if store.open("marea", "solo", folder) != OK:
		_unavailable = store.last_error
	else:
		_restore()
	if not _unavailable.is_empty():
		hud.flash("Дела недоступны", _unavailable, false)
	elif store.recovered:
		hud.flash("Мареа", "Прогресс восстановлен из резервной копии.")
	elif state.stage == "task":
		hud.flash("Продолжаем дело «%s»" % state.title, state.text)


func _restore() -> void:
	var paid: Array[String] = []
	for id in jobs.ids():
		if store.completed(id):
			paid.append(id)
	_unavailable = jobs.setup(_district.home.origin, paid, store.checkpoint())
	if _unavailable.is_empty():
		_sync()


func _position() -> Vector3:
	return _player.vehicle.global_position if _player.vehicle else _player.global_position


func _near_base() -> bool:
	if not is_instance_valid(_base) or not _base.is_inside_tree() or absf(_base.speed_kmh()) > 1.0:
		return false
	if _player.vehicle:
		return _player.vehicle == _base
	var local := _base.to_local(_player.global_position)
	var box: AABB = _district.plan.catalog.bounds("mesa_suntrail")
	return absf(local.y) < 2.5 and local.distance_to(local.clamp(box.position, box.end)) <= 2.4


func _can_use() -> bool:
	return _player.can_interact() and _player.is_on_floor() and not _player.street_action \
			and jobs.can_interact(_player.global_position)


func open_book() -> bool:
	if not _unavailable.is_empty():
		hud.flash("Дела недоступны", _unavailable, false)
		return false
	book.present(state, store, _near_base(), _can_use())
	return true


func _command(id: String) -> void:
	match id:
		"interact": interact()
		"cancel": _commit(jobs.cancel())
		"map":
			if state.stage == "offer":
				_tracking_offer = true
				_sync()
		"replay":
			_tracking_offer = true
			_commit(jobs.replay())
		"close": pass
		_: return
	book.hide()
	close_book.emit(id == "map")


func interact() -> void:
	if _unavailable.is_empty() and _can_use():
		if _contacts and state.place in ["records", "clock"]:
			_contacts.greet()
		_commit(jobs.interact(_player.global_position))


func interrupt_pursuit() -> void:
	if state.get("stage") == "pursuit":
		var event := jobs.cancel()
		event.text = "Во время розыска нельзя переносить игрока. Начни дело заново у автодома."
		_commit(event)


func _commit(event: Dictionary) -> void:
	if event.event == "none":
		return
	# Persist the reward, contact and final checkpoint in a single transaction.
	# Restore the last durable step on any error, before showing the next goal.
	var result: Error
	if event.event == "completed" and not event.replay:
		result = store.complete_job(event.id, event.reward, event.contact)
	else:
		result = store.save_checkpoint(jobs.checkpoint())
	if result != OK:
		_restore()
		hud.flash("Прогресс не записан", store.last_error, false)
		return
	_tracking_offer = event.event == "offer"
	_sync()
	var ok: bool = event.event not in ["cancelled", "failed"]
	_ui.sounds.cue("accept" if ok else "undo")
	if not store.last_error.is_empty():
		hud.flash("Сохранение", store.last_error, false)
	elif event.event == "completed":
		var title := "Дело завершено" if event.replay else "Дело завершено    +%d $" % event.reward
		hud.flash(title, event.text)
	elif not ok:
		hud.flash("Задержание" if event.event == "failed" else "Дело отменено", event.text, false)
	elif state.stage == "task":
		hud.flash(event.text if not event.text.is_empty() else state.caption, state.text)
	elif not event.text.is_empty():
		hud.flash(state.title, event.text)


func _sync() -> void:
	state = jobs.state()
	state.tracked = _tracking_offer or state.stage == "task"
	_props()
	if state.tracked:
		_ui.minimap.set_objective(state.at, state.caption)
	else:
		_ui.minimap.clear_objective()
	_ui.minimap.clear_patrol()
	if store.completed(Jobs.FIRST_ID) and not _district.has_node("SideBRecord"):
		var record := Record.new()
		record.position = jobs.place("records") + Vector3(1.45, 1.51, .7)
		_district.add_child(record)
	var at_pickup: bool = state.stage == "task" and state.place == "hall"
	if at_pickup or state.stage == "pursuit":
		if not patrol:
			patrol = Patrol.new()
			_district.add_child(patrol)
		var network := _ui.minimap.network_for(null, _district.motion)
		if not network:
			network = District.Document.RouteNetwork.new()
			network.build(_district.plan.layout, _district.plan.objects)
		patrol.configure(network, jobs.place("witness"), state.at)
		if state.stage == "pursuit":
			state.witness = jobs.place("witness")
			patrol.start()
		else:
			patrol.standby(true)
	elif patrol:
		patrol.stop()
	_refresh()


## Physical props belong to the play copy only. The reel is the removable
## mesh, so collecting it leaves the empty case and its collision intact.
func _props() -> void:
	if not _contacts and state.place in ["records", "clock"]:
		_contacts = Contacts.new()
		_district.add_child(_contacts)
		_contacts.configure(_player, jobs.place("records"), jobs.place("clock"))
	if _contacts:
		_contacts.show_contacts(state.place == "records", state.place == "clock")
	if state.place == "hall":
		if not _case:
			_case = Case.instantiate()
			_case.name = "CoastlightCase"
			_case.position = state.at + Vector3(-.89, 0, -.46)
			_case.rotation.y = PI + .12
			_district.add_child(_case)
		_case.get_node("concert_reel_case/Extension").visible = state.stage == "task"
	elif _case:
		_case.queue_free()
		_case = null
	if state.place == "cinema":
		if not _posters:
			_posters = Posters.instantiate()
			_posters.name = "PosterBox"
			_posters.position = state.at + Vector3(1.61, .17, -1.10)
			_posters.rotation.y = PI - .34
			_district.add_child(_posters)
	elif _posters:
		_posters.queue_free()
		_posters = null


func resume(in_city: bool) -> void:
	book.hide()
	hud.visible = in_city
	if in_city and not state.is_empty():
		if patrol and state.stage == "task":
			patrol.standby(state.place == "hall")
		_refresh()


func advance(delta: float) -> void:
	if state.is_empty() or not hud.visible:
		return
	if state.stage == "pursuit":
		var result := patrol.advance(delta, _position(), _player.vehicle)
		if not result.is_empty():
			_commit(jobs.pursuit(result == "escaped"))
			return
	_hud_elapsed += delta
	if _hud_elapsed >= .1:
		_refresh()


func _refresh() -> void:
	_hud_elapsed = 0.0
	# A player can park the camper elsewhere before taking or retrying a job.
	if state.place == "home" and is_instance_valid(_base) and _base.is_inside_tree():
		var door := _base.to_global(_door)
		if door.is_finite() and door.distance_to(state.at) > .5:
			jobs.move_home(door)
			state.at = door
			if state.tracked:
				_ui.minimap.set_objective(door, state.caption)
	var status := {}
	if state.stage == "pursuit":
		status = patrol.status()
		_ui.minimap.set_patrol(status.at)
	state.distance = _position().distance_to(state.at) if state.at.is_finite() else INF
	hud.update_job(state, _can_use(), _player.vehicle != null, _near_base(), status)

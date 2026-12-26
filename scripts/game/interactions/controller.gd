extends RefCounted

## One input owner per play copy. Providers describe targets and actions,
## while this controller owns reach, focus, cancellation and confirmations.
const Focus := preload("res://scripts/game/interactions/focus.gd")
const Menu := preload("res://scripts/game/interactions/menu.gd")
const Prompt := preload("res://scripts/game/interactions/prompt.gd")
const Signs := preload("res://scripts/game/interactions/signs.gd")
const Rides := preload("res://scripts/game/interactions/rides/service.gd")
const HOLD := .35
const SCAN := .075

var menu := Menu.new()
var prompt := Prompt.new()
var rides := Rides.new()
var current := {}
var _host: Node
var _focus: Focus
var _providers: Array[RefCounted] = []
var _active: Array[RefCounted] = []
var _inventory: RefCounted
var _extras: Array[RefCounted] = []
var _near: Array[Dictionary] = []
var _index := 0
var _held := 0.0
var _next_scan := 0.0
var _locked := {}


func setup(session: Node) -> void:
	_host = session
	_focus = Focus.new(session.player)
	for view: Control in [prompt, menu]:
		session.ui._root.add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.back.connect(_back)
	menu.shift.connect(_shift)
	menu.choose.connect(_perform)
	menu.browse.connect(session.ui.sounds.cue.bind("browse"))
	register(Signs.new())
	register(rides)
	register(preload("res://scripts/game/interactions/neighbours/provider.gd").new())
	register(preload("res://scripts/game/interactions/commerce/provider.gd").new())
	register(preload("res://scripts/game/interactions/neighbours/furniture.gd").new())
	register(preload("res://scripts/game/interactions/vehicles/provider.gd").new())
	register(preload("res://scripts/game/interactions/mesa/provider.gd").new())
	session.ui.minimap.bind_interactions(session)


func register(provider: RefCounted) -> void:
	_providers.append(provider)
	if provider.has_method(&"nearby"):
		_focus.moving.append(provider)
	if provider.has_method(&"seated_target"):
		_focus.seat = provider
	if provider.has_method(&"driver_target"):
		_focus.driver = provider
	if provider.has_method(&"advance"):
		_active.append(provider)
	if provider.has_method(&"inventory_target"):
		_inventory = provider
	if provider.has_method(&"inventory_actions"):
		_extras.append(provider)
	provider.setup(_host, self)


func add_target(provider: RefCounted, target: Dictionary) -> void:
	_focus.add_target(provider, target)


func inventory_provider() -> RefCounted:
	return _inventory


## Read-only view for map and route queries. Use targets() below for a
## list the caller can reorder or shorten.
func static_targets(kind: String) -> Focus.StaticTargets:
	return _focus.groups.get(kind)


func targets(kind := "") -> Array[Dictionary]:
	if kind.is_empty():
		return _focus.places.duplicate()
	var group := static_targets(kind)
	if group:
		return group.rows.duplicate()
	return []


func can_see(point: Vector3, owner: Node3D = null) -> bool:
	return _focus.can_see(point, owner)


func _notify(method: StringName) -> void:
	if not _locked.is_empty() and _locked.provider.has_method(method):
		_locked.provider.call(method, _locked.target)


func cancel() -> void:
	_notify(&"closed")
	_locked = {}
	current = {}
	_near.clear()
	_next_scan = 0
	_held = 0
	if is_instance_valid(menu):
		menu.hide()
	if is_instance_valid(prompt):
		prompt.clear()


func _close() -> void:
	_host.ui.sounds.cue("close")
	_host.resume()


func _back() -> void:
	var provider: RefCounted = _locked.provider
	if provider.has_method(&"back") and _reachable(_locked) and provider.back(_locked.target):
		_host.ui.sounds.cue("browse")
		_present()
		return
	_close()


func _scan() -> void:
	_next_scan = SCAN
	if rides.waiting:
		_near.clear()
		current = {}
		return
	_near = _focus.find(current.get("id", ""))
	current = {} if _near.is_empty() else _near[0].target


func _reachable(entry: Dictionary) -> bool:
	if not _focus.available() or _host.ports:
		return false
	if entry.provider == _inventory and not entry.target.has("point"):
		return not _host.player.vehicle
	if not menu.visible:
		_scan()
	# Revalidate without changing the order of the open target picker.
	for item in _focus.find() if menu.visible else _near:
		if item.provider == entry.provider and item.target.id == entry.target.id:
			return true
	return false


func validate_menu(delta: float) -> void:
	# The simulation is frozen, but an external command can still remove a
	# target or change seats. Never carry a stale selection to checkout.
	_next_scan -= delta
	if _next_scan <= 0:
		_next_scan = .15
		if not _reachable(_locked):
			_close()


func advance(delta: float) -> void:
	if not _host.ports:
		for provider in _active:
			provider.advance(delta)
	if _host.ports or not _focus.available():
		if not current.is_empty() or not _locked.is_empty() or prompt.reply.visible:
			cancel()
		return
	_next_scan -= delta
	if _next_scan <= 0:
		_scan()
		if not _locked.is_empty() and _locked.target.has("point") and current.get("id") != _locked.target.id:
			cancel()
			return
	if not _locked.is_empty():
		_held += delta
		if _held >= HOLD:
			if _reachable(_locked):
				_open()
			else:
				cancel()


func track(delta: float) -> void:
	if not current.is_empty() or prompt.marker.visible or prompt.reply.visible:
		prompt.track(_host.player.camera, current, _held / HOLD, _host.ui.hints_enabled(), delta)


func handle(event: InputEvent) -> bool:
	if menu.visible and event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT: menu.go_back()
			MOUSE_BUTTON_WHEEL_UP: menu.navigate(KEY_UP)
			MOUSE_BUTTON_WHEEL_DOWN: menu.navigate(KEY_DOWN)
			_: return false
		return true
	if not event is InputEventKey or event.echo:
		return false
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if menu.visible:
		if not event.pressed:
			return false
		if key in [KEY_M, KEY_TAB] or (key == KEY_J and _host.outing and not _host.ports):
			# Release the provider now. Session opens the next menu while
			# keeping the district, physics and world audio paused.
			_host.ui.sounds.cue("close")
			cancel()
			return false
		if key == KEY_I and _inventory and not _host.player.vehicle:
			# The inventory is the last tab and can be reached directly from a shop.
			if _locked.target.has("point"):
				_shift(_near.size() - 1 - _index)
			else:
				_close()
			return true
		return menu.navigate(key)
	if not _host.player.enabled or _host.ports:
		return false
	if key == KEY_E and rides.waiting:
		if event.pressed:
			rides.clear()
			cancel()
		return true
	if key in [KEY_F, KEY_E] and _host.player.vehicle is Rides.Passenger:
		return true
	if not _locked.is_empty():
		if key == KEY_E:
			if not event.pressed:
				_tap()
			return true
		if event.pressed and key in [KEY_F, KEY_Q, KEY_R, KEY_I]:
			cancel()
	if not event.pressed or key not in [KEY_E, KEY_I] or not _focus.available():
		return false
	if key == KEY_I and (not _inventory or _host.player.vehicle):
		return false
	_scan()
	# When looking away from a nearby door, keep its original E shortcut.
	if key == KEY_E and _near.is_empty() and _host.player.door_in_reach():
		return false
	if key == KEY_I or _near.is_empty():
		if not _inventory:
			return false
		_locked = {"provider": _inventory, "target": _inventory.inventory_target()}
	else:
		_locked = _near[0]
	prompt.clear()
	_held = 0
	_notify(&"pressed")
	if key == KEY_I:
		_open()
	return true


func _tap() -> void:
	if not _reachable(_locked) or not _locked.target.has("point"):
		cancel()
		return
	var quick: String = _locked.target.get("quick", "")
	if not quick.is_empty():
		for action: Dictionary in _locked.provider.actions(_locked.target):
			if action.id == quick and not Menu.needs_confirmation(action) and not action.get("disabled", ""):
				_perform(action, 0)
				return
	_open()


func _open() -> void:
	if _inventory and not _host.player.vehicle:
		var bag := _locked if not _locked.target.has("point") else {
				"provider": _inventory, "target": _inventory.inventory_target()}
		_near.append(bag)
	_index = 0
	for i in _near.size():
		if _near[i].target.id == _locked.target.id:
			_index = i
			break
	_host._pause(true)
	_host.ui.hud.hide()
	_host.ui.minimap.hide()
	_host.ui.sounds.cue("open")
	prompt.clear()
	_notify(&"opened")
	_present()


func _shift(direction: int) -> void:
	if _near.size() < 2:
		return
	var next := wrapi(_index + direction, 0, _near.size())
	if not _reachable(_near[next]):
		_close()
		return
	_notify(&"closed")
	_index = next
	_locked = _near[_index]
	_notify(&"pressed")
	_notify(&"opened")
	_host.ui.sounds.cue("browse")
	_present()


func _present(reply := {}) -> void:
	var provider: RefCounted = _locked.provider
	var target: Dictionary = _locked.target
	var subtitle := ""
	if provider.has_method(&"subtitle"):
		subtitle = provider.subtitle(target)
	var actions: Array = provider.actions(target)
	if provider == _inventory and not target.has("point") and not (provider.has_method(&"in_submenu") and provider.in_submenu()):
		for source in _extras:
			for action: Dictionary in source.inventory_actions():
				action._source = source
				actions.append(action)
	menu.present(target, _index, _near.size(), actions, subtitle, reply)


func _perform(action: Dictionary, amount: int) -> void:
	var choosing := menu.visible
	if choosing and not _reachable(_locked):
		_close()
		return
	var target: Dictionary = _locked.target
	var source: RefCounted = action.get("_source", _locked.provider)
	var result: Dictionary = source.perform(target, action, amount)
	if not result.get("silent", false):
		_host.ui.sounds.cue("accept" if result.get("ok", true) else "undo")
	if choosing and result.get("stay", false):
		_present(result)
		return
	if choosing:
		_host.resume()
	else:
		cancel()
	_scan()
	prompt.answer(result, target)

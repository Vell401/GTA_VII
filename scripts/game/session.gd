extends Node

## One local session owns its simulation, controls and temporary vehicles.
## The host keeps the original Document and editor viewport throughout play.
signal return_requested

const Document := preload("res://tools/city_editor/document.gd")
const District := preload("res://scripts/game/session/district.gd")
const JobController := preload("res://scripts/game/jobs/job_controller.gd")
const Interactions := preload("res://scripts/game/interactions/controller.gd")
const Fleet := preload("res://scripts/game/session/fleet.gd")
const Player := preload("res://scripts/game/player/player.gd")
const Ports := preload("res://scripts/game/transit/ports.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Clock := preload("res://scripts/world/time_of_day.gd")
const Overlay := preload("res://scripts/game/session/overlay.gd")
const Soundscape := preload("res://scripts/audio/soundscape.gd")
const AudioWarmup := preload("res://scripts/game/session/audio_warmup.gd")
const StyleBook := preload("res://scripts/life/style_book.gd")
const WALK := "WASD • шаг    Shift • бег    Пробел • прыжок    C • образ    K • гардероб"
const DRIVE := "W/S • газ / тормоз    A/D • руль    Пробел • ручник"

var player: Player
var district: District
var outing: JobController
var interactions: Interactions
var campaign_directory := "user://campaigns"
var drive_prefs_path := Overlay.DriveHud.PREFS
var wardrobe_path := StyleBook.FILE
var _wardrobe: CanvasLayer
var lighting: Lighting
var time_minutes: int:
	get:
		return lighting.time_minutes if lighting else _initial_time_minutes
var ui: Overlay
var fleet := Fleet.new()
var ports: Ports
var _port_group := ""
var _world: Node3D
var _soundscape: Soundscape
var _audio_warmup: AudioWarmup
var _loan: Node3D
var _initial_time_minutes := Clock.DAY_MINUTES
var _initial_taa := false
var _initial_pause := false
var _playing := false
var _from_pause := false
var _hud_elapsed := 0.0
var _notice := ""
var _notice_left := 0.0
var _commands: Dictionary[String, String] = {}


func start(plan: Document, evening: bool, fps_counter: Overlay.FpsCounter = null,
		initial_time_minutes := -1) -> Error:
	if not is_inside_tree() or _world:
		return ERR_UNCONFIGURED
	process_mode = Node.PROCESS_MODE_ALWAYS
	_initial_taa = get_viewport().use_taa
	_initial_time_minutes = initial_time_minutes if initial_time_minutes >= 0 else (
			Clock.EVENING_MINUTES if evening else Clock.DAY_MINUTES)
	_initial_pause = get_tree().paused
	_playing = true
	_world = Node3D.new()
	_world.name = "World"
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	lighting = Lighting.new()
	_world.add_child(lighting)
	player = Player.new()
	player.name = "Player"
	player.piloting_changed.connect(lighting.set_flight_shadows)
	_world.add_child(player)
	if FileAccess.file_exists(wardrobe_path):
		player._avatar.apply_style(StyleBook.new().restore(wardrobe_path))
	district = District.new()
	_world.add_child(district)
	var error := district.build(plan, fleet, player)
	if error:
		_restore_host()
		return error
	_spawn_home()
	_audio_warmup = AudioWarmup.new(district)
	_soundscape = Soundscape.new()
	_world.add_child(_soundscape)
	_soundscape.configure(district.plan)
	lighting.configure_plan(district.plan.layout.pieces.size() >= District.RoadLod.LARGE_PLAN)
	lighting.set_time_minutes(_initial_time_minutes)
	lighting.follow(player.camera, [], district, district.fixtures)
	ui = Overlay.new()
	ui.drive.preferences_path = drive_prefs_path
	add_child(ui)
	ui.configure(fleet, fps_counter)
	ui.minimap.configure(district.plan, district.home.origin, ui.minimap.network_for(plan, district.motion))
	ui.set_time_minutes(time_minutes)
	ui.time_slider.time_changed.connect(set_time_minutes)
	ui.resume_requested.connect(resume)
	ui.return_button.pressed.connect(request_return)
	ui.home_requested.connect(return_home)
	ui.transport_requested.connect(open_transport)
	ui.time_requested.connect(toggle_evening)
	if plan == null:
		outing = JobController.new()
		outing.start(district, ui, player, campaign_directory)
		outing.close_book.connect(_close_book)
	interactions = Interactions.new()
	interactions.setup(self)
	interactions.register(preload("res://locations/casa_de_la_garza/scripts/island_interactions.gd").new())
	ui.chosen.connect(select_vehicle)
	ui.back_requested.connect(_back)
	get_window().focus_exited.connect(_focus_lost)
	_audio_warmup.finish()
	resume()
	return OK


func _exit_tree() -> void:
	_restore_host()
	if is_instance_valid(district) and not district.get_parent():
		district.free()


func _restore_host() -> void:
	if not _playing:
		return
	_playing = false
	if interactions:
		interactions.cancel()
	lighting.set_flight_shadows(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = _initial_pause
	get_viewport().use_taa = _initial_taa
	RenderingServer.global_shader_parameter_set("city_twilight", Clock.twilight(_initial_time_minutes))


func request_return() -> void:
	if not _playing:
		return
	player.enabled = false
	if is_instance_valid(player.vehicle):
		player.vehicle.set_driver(false)
	_restore_host()
	return_requested.emit()


func _input(event: InputEvent) -> void:
	if not _playing or not ui:
		return
	var from_actions := interactions.menu.visible
	if interactions.handle(event):
		get_viewport().set_input_as_handled()
		return
	if interactions.menu.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if is_instance_valid(_wardrobe):
		return
	if outing and outing.book.visible:
		if key in [KEY_J, KEY_ESCAPE]:
			_close_book(false)
			get_viewport().set_input_as_handled()
		return
	if ui.minimap.expanded:
		match key:
			KEY_M, KEY_ESCAPE:
				resume()
			KEY_SPACE:
				ui.minimap.center_on_player()
			KEY_DELETE:
				ui.minimap.clear_waypoint()
			KEY_TAB:
				open_transport()
	elif key == KEY_ESCAPE:
		_back()
	elif key == KEY_TAB:
		if ui.transport_menu.visible:
			_back()
		else:
			open_transport()
	elif ui.transport_menu.visible:
		if not ui.navigate(key):
			return
	elif key == KEY_L:
		toggle_evening()
	elif not player.enabled and not from_actions:
		return
	elif outing and not ports and key == KEY_J:
		if outing.open_book():
			ui.sounds.cue("open")
			_pause()
			ui.hud.hide()
			ui.minimap.hide()
		elif from_actions:
			resume() # The campaign is unavailable and no menu took over.
	elif outing and not ports and key == KEY_Q:
		outing.interact()
	elif key == KEY_K:
		open_wardrobe()
	elif key == KEY_M:
		ui.sounds.cue("open")
		ui.minimap.track(player, ports, 0.0)
		_pause()
		ui.minimap.show()
		ui.open_map()
	elif key == KEY_R:
		reset_active()
	elif key == KEY_F:
		if is_instance_valid(player.vehicle):
			var hint := _hint()
			if not hint.begins_with("F  "):
				_notice = hint
				_notice_left = 1.7
			return
		if not _can_transfer(player.hint()):
			return
		var id := district.transfer_at(player.global_position)
		if id.is_empty():
			return
		select_vehicle(id)
	else:
		return
	get_viewport().set_input_as_handled()


func _can_transfer(hint: String) -> bool:
	# Let the player's regular F handler stand up from a bench first.
	return not ports and hint.is_empty() and player.can_interact() and not player.street_action


func _focus_lost() -> void:
	if _playing and (player.enabled or interactions.menu.visible):
		pause_game()


func _back() -> void:
	if player.enabled or (ui.transport_menu.visible and _from_pause):
		pause_game()
	else:
		resume()


func _pause(choosing := false) -> void:
	if not choosing:
		interactions.cancel()
	if outing:
		outing.hud.hide()
	player.enabled = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_book(show_map: bool) -> void:
	outing.book.hide()
	if show_map:
		ui.minimap.track(player, ports, 0.0)
		ui.minimap.show()
		ui.open_map()
	else:
		ui.sounds.cue("close")
		resume()


func pause_game() -> void:
	ui.sounds.cue("close" if ui.transport_menu.visible else "open")
	_pause()
	ui.open_pause(_location(), time_minutes)


func open_transport() -> void:
	ui.sounds.cue("open")
	_from_pause = ui.pause_menu.visible
	_pause()
	var current := str(player.vehicle.get_meta(&"model_id")) if player.vehicle else ""
	ui.open_transport(current, district.plan.title)


func resume(confirmed := false) -> void:
	interactions.cancel()
	if confirmed:
		ui.sounds.cue("accept")
	elif ui.pause_menu.visible or ui.transport_menu.visible or ui.minimap.expanded:
		ui.sounds.cue("close")
	ui.close_menus()
	get_tree().paused = false
	player.enabled = true
	if outing:
		outing.resume(ports == null)
	_notice_left = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.minimap.track(player, ports, 0.0)
	_update_hud()


func open_wardrobe() -> void:
	if not player.enabled or ports or player.vehicle or not player.is_on_floor() \
			or player._reaction.locked or is_instance_valid(_wardrobe):
		return
	ui.sounds.cue("open")
	_pause()
	_wardrobe = CanvasLayer.new()
	_wardrobe.name = "Wardrobe"
	_wardrobe.layer = 90
	add_child(_wardrobe)
	var room := preload("res://scripts/life/wardrobe.gd").new()
	room.in_game = true
	room.file_path = wardrobe_path
	room.equipped = player._avatar.style()
	room.closed.connect(_close_wardrobe)
	room.applied.connect(_close_wardrobe)
	_wardrobe.add_child(room)
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _close_wardrobe(data := {}) -> void:
	if not data.is_empty():
		player._avatar.apply_style(data)
	_wardrobe.hide()
	_wardrobe.queue_free()
	_wardrobe = null
	ui.sounds.cue("close" if data.is_empty() else "accept")
	resume()


func set_time_minutes(minutes: int) -> void:
	lighting.set_time_minutes(minutes)
	ui.set_time_minutes(time_minutes)


func toggle_evening() -> void:
	set_time_minutes(Clock.DAY_MINUTES if lighting.evening else Clock.EVENING_MINUTES)
	if ui.pause_menu.visible:
		ui.sounds.cue("browse")


func _spawn_home() -> void:
	var pose := district.home
	player.spawn_at(pose.origin, pose.origin + Vector3.UP * 1.65 - pose.basis.z * 12.0)


func _leave_transport() -> void:
	interactions.rides.clear()
	# Leave the seat before freeing the controller or detaching its district.
	if player.vehicle:
		_spawn_home()
	if _loan:
		if _loan in district.parked:
			_loan.reset_at(_loan.get_meta(&"spawn"))
			_loan.force_update_transform()
		else:
			_loan.free()
		_loan = null
	if ports:
		ports.free()
		ports = null
		_port_group = ""


func _return_to_city() -> void:
	_leave_transport()
	if not district.get_parent():
		_world.add_child(district)


func return_home() -> void:
	if outing:
		outing.interrupt_pursuit()
	_return_to_city()
	district.restore_parking()
	_spawn_home()
	lighting.follow(player.camera, [], district, district.fixtures)
	resume()


func select_vehicle(id: String) -> bool:
	if not _playing or not fleet.entries.has(id):
		return false
	if outing:
		outing.interrupt_pursuit()
	var record := fleet.entries[id]
	var vehicle: Node3D
	if record.group == "vehicle":
		_return_to_city()
		vehicle = district.find_car(id)
		var pose := district.spawns.car(record.bounds.size, vehicle)
		if not pose.origin.is_finite():
			return_home()
			_notice = "Здесь нет свободного места для машины"
			_notice_left = 3.0
			return false
		if vehicle:
			vehicle.reset_at(pose)
		else:
			vehicle = fleet.create(id, pose)
			_world.add_child(vehicle)
		_loan = vehicle
	else:
		_leave_transport()
		# Hiding a Node3D alone would leave collisions and road lights active.
		# Retain the city outside the tree while the player uses a port.
		if district.get_parent():
			_world.remove_child(district)
		_port_group = record.group
		ports = Ports.new()
		_world.add_child(ports)
		var pose := ports.build(id)
		vehicle = fleet.create(id, pose)
		ports.add_child(vehicle)
	var boarded := player.board(vehicle)
	if not boarded:
		return_home()
		return false
	if ports:
		lighting.follow(player.camera, [], district)
	else:
		lighting.follow(player.camera, [], district, district.fixtures)
	resume(true)
	return true


func reset_active() -> void:
	if outing:
		outing.interrupt_pursuit()
	var target := player.vehicle
	if not target or target is Interactions.Rides.Passenger:
		return_home()
		return
	var pose: Transform3D = target.get_meta(&"spawn")
	if target is Fleet.Car:
		var record := fleet.entries[target.get_meta(&"model_id")]
		pose = district.spawns.car(record.bounds.size, target)
		if not pose.origin.is_finite():
			return_home()
			return
	target.reset_at(pose)
	player.board(target)
	_notice_left = 0.0
	ui.minimap.track(player, ports, 0.0)
	_update_hud()


func _process(delta: float) -> void:
	if not _playing or not player.enabled:
		return
	# Navigation and attitude follow the camera, independently of the text.
	interactions.track(delta)
	ui.minimap.track(player, ports, delta)
	ui.track_driver(player.vehicle as Fleet.Car)
	if player.vehicle is Fleet.Aircraft:
		ui.flight.horizon.set_attitude(player.vehicle.global_basis)


func _physics_process(delta: float) -> void:
	if _playing and interactions.menu.visible:
		interactions.validate_menu(delta)
		return
	if not _playing or not player.enabled:
		return
	var at := player.vehicle.global_position if player.vehicle else player.global_position
	if not at.is_finite() or (ports.out_of_bounds(at) if ports else district.spawns.out_of_bounds(at)):
		reset_active()
	if outing and not ports:
		outing.advance(delta)
	interactions.advance(delta)
	if not player.enabled:
		return
	_soundscape.mix(delta, player, district, _port_group, lighting.evening)
	_notice_left -= delta
	_hud_elapsed += delta
	if _hud_elapsed >= 0.095:
		_hud_elapsed = 0.0
		_update_hud()


func _location() -> String:
	if not ports:
		return district.plan.title
	if _port_group == "rail":
		return "Линия Ocean Line"
	if _port_group == "aircraft":
		return "Аэродром Джунипер"
	return "Причал Джунипер"


func _hint() -> String:
	var hint := player.hint()
	if player.vehicle:
		if hint == "Для выхода остановитесь":
			if player.vehicle is Fleet.Boat:
				return "Остановитесь у причала"
			if player.vehicle is Fleet.Aircraft:
				if player.vehicle.flight_info().crashed:
					return ""
				return "Приземлитесь и остановитесь"
			if player.vehicle is Fleet.Train:
				return "Дождитесь открытия дверей на станции"
		return hint
	if _can_transfer(hint):
		var id := district.transfer_at(player.global_position)
		if not id.is_empty():
			return "F  Перейти к управлению · %s" % fleet.entries[id].title
	return hint


func _update_hud() -> void:
	ui.track_driver(player.vehicle as Fleet.Car)
	var model := {}
	var speed := 0.0
	var flight := {}
	var commands := WALK
	var hint := _hint()
	if player.vehicle is Interactions.Rides.Passenger:
		model = {"group": "passenger", "title": "Baylink"}
		speed = player.vehicle.speed_kmh()
		commands = "Выход на следующей остановке"
		hint = ""
	elif player.vehicle:
		model = fleet.entries[player.vehicle.get_meta(&"model_id")]
		speed = player.vehicle.speed_kmh()
		commands = DRIVE if model.group == "vehicle" else _controls_hint(model.id)
		if player.vehicle is Fleet.Aircraft:
			ui.flight.horizon.set_attitude(player.vehicle.global_basis)
			flight = player.vehicle.flight_info()
			if ports and not flight.crashed:
				flight.boundary = _airfield_warning(player.vehicle)
			var warning := ""
			if not str(flight.get("boundary", "")).is_empty():
				warning = "high" if flight.boundary.begins_with("До потолка") else "limit"
			player.vehicle.sound.warning(warning, flight.stall)
		if (speed > 2.0 or not flight.get("grounded", true)) and not hint.begins_with("F  "):
			hint = ""
	if flight.get("crashed", false):
		hint = ""
	elif _notice_left > 0.0:
		hint = _notice
	ui.update_hud(_location(), model, speed, hint, commands, flight)


func _airfield_warning(aircraft: Fleet.Aircraft) -> String:
	var at := aircraft.global_position
	var margin := Ports.airfield_margin(at)
	# Allow a fast jet time to bank and turn. Keep a smaller caution area
	# at the edge even when moving parallel to the boundary.
	var ahead := Ports.airfield_margin(at + aircraft.velocity * 12.0)
	if margin.y < maxf(70.0, aircraft.velocity.y * 6.0):
		return "До потолка зоны %d м  ·  Снижайтесь" % roundi(margin.y)
	var distance := minf(margin.x, margin.z)
	if distance > 220.0 and minf(ahead.x, ahead.z) > 120.0:
		return ""
	var start: Transform3D = aircraft.get_meta(&"spawn")
	var home := start.origin - at
	var nose := -aircraft.global_basis.z
	var course := Vector2(nose.x, nose.z)
	var direction := "Развернитесь к аэродрому"
	if course.length_squared() > 0.05:
		var angle := rad_to_deg(course.angle_to(Vector2(home.x, home.z)))
		if absf(angle) < 12.0:
			direction = "Старт впереди"
		elif absf(angle) < 160.0:
			direction = "Старт %s на %d°" % ["справа" if angle > 0.0 else "слева", roundi(absf(angle))]
		else:
			direction = "Старт позади"
	return "До границы %d м  ·  %s" % [roundi(distance), direction]


func _controls_hint(id: String) -> String:
	# A placed helicopter or a moored boat can also be piloted on a custom plan.
	if not _commands.has(id):
		var helper := ports if ports else Ports.new()
		_commands[id] = helper.controls_hint(id)
		if not ports:
			helper.free()
	return _commands[id]

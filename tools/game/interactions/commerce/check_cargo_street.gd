extends "res://tools/game/interactions/commerce/cargo_case.gd"

## Start at the counter. From acceptance through payment this test uses
## walking, looking, driving and interaction controls with live traffic.
const Signals := preload("res://scripts/mobility/traffic_signals.gd")
const BOOT := Vector3(0, 0, 3.65)

var steering := 0
var throttle := false
var slowing := false
var clock: SignalClock


## CityMotion and the visible signal lenses must see the same passage
## of time at 30 or 60 fixed frames, independently of rendering load.
class SignalClock extends Node:
	var motion: Node3D
	var lamps: Signals.PhaseClock
	var elapsed := 0.

	func _physics_process(delta: float) -> void:
		elapsed += delta
		var now := roundi(elapsed * 1000)
		motion._step(delta, now)
		motion._draw(delta)
		if lamps:
			lamps.advance(now)


func _sync_clock(start: float) -> void:
	if "--live-clock" in OS.get_cmdline_user_args():
		return
	clock = SignalClock.new()
	clock.elapsed = start
	clock.motion = game.district.motion
	clock.lamps = game.district.find_child("TrafficSignals", true, false) as Signals.PhaseClock
	if clock.lamps:
		clock.lamps.set_process(false)
	clock.motion.set_physics_process(false)
	clock.motion.add_child(clock)


func _initialize() -> void:
	_run.call_deferred(_campaign, _cleanup, "CARGO_STREET_CHECK", "cargo-street")


func _cleanup() -> void:
	_check(not paused and not steering and not throttle and not slowing, "All keys released")


func _campaign() -> void:
	_sync_clock(8.)
	await _ticks()
	var car := game.district.find_car("pacifica_wagon") as Car
	var home := game.district.find_car("mesa_suntrail") as Car
	var coach_bay := home.global_transform
	var parked := car.global_transform
	if not await _take_order() or not await _collect(car):
		return
	_check(car.global_position.distance_to(parked.origin) < .1, "The original Pacifica is still in its bay")
	if not await _street(car):
		return
	_check(_order().tip == Shifts.TIP, "No hard contact with the local traffic")
	var fare: int = _order().reward + Shifts.TIP
	if await _deliver(car):
		_check(game.outing.store.balance() == fare, "Door-to-door trip paid in full")
		_check(home.global_transform.is_equal_approx(coach_bay), "The family coach remained in its original bay")


func _walk(at: Vector3) -> bool:
	var player := game.player
	var running := player.global_position.distance_to(at) > 5.
	_down(KEY_W, true)
	if running:
		_down(KEY_SHIFT, true)
	for i in 310:
		var gap := (at - player.global_position).slide(Vector3.UP)
		if gap.length() < .11:
			break
		if running and gap.length() < 1.65:
			running = false
			_down(KEY_SHIFT, false)
		player.camera.heading = atan2(-gap.x, -gap.z)
		await physics_frame
	_down(KEY_W, false)
	_down(KEY_SHIFT, false)
	await _ticks()
	return _check(player.global_position.distance_to(at) < .35 and player.is_on_floor(),
			"Walk to %s, stopped at %s" % [at, player.global_position])


func _box(car: Car, load: bool) -> bool:
	var aim := car.to_global(Vector3(0, .92, 0))
	game.player.camera.on_foot(game.player.global_position, aim, true)
	await _ticks()
	var action := "cargo.load" if load else "cargo.unload"
	if not _check(game.interactions.current.get("quick") == action, "Face the boot for " + action):
		return false
	await _shot("01-pacifica" if load else "02-laundrette")
	_tap(KEY_E)
	return _check(_order().step == (2 if load else 3), "Move the order with E")


func _collect(car: Car) -> bool:
	# Follow the outer edge of the pavement past the palms. Cross when
	# both pairs of lanes are clear, then walk round to the driver door.
	var boot := car.to_global(BOOT)
	var curb := Vector3(boot.x, game.player.global_position.y, Shifts.point(_order().stops[1]).z - 2.12)
	if not await _walk(Vector3(game.player.global_position.x, curb.y, curb.z)):
		return false
	if not await _walk(curb) or not await _gap(boot, true):
		return false
	if not await _walk(boot) or not await _box(car, true):
		return false
	var door := car.access_points()[0]
	if not await _walk(car.to_global(BOOT + Vector3.RIGHT * door.x)) or not await _walk(car.to_global(door)):
		return false
	_tap(KEY_F)
	await _ticks()
	return _check(game.player.vehicle == car, "F enters the parked Pacifica from the street")


func _deliver(car: Car) -> bool:
	_tap(KEY_F)
	await _ticks()
	if not _check(not game.player.vehicle, "Disembark at the receiving store"):
		return false
	var local := car.to_local(game.player.global_position)
	if not await _walk(car.to_global(BOOT + Vector3.RIGHT * local.x)) \
			or not await _walk(car.to_global(BOOT)) or not await _box(car, false):
		return false
	var counter := _shop_at(_marker())
	if not _check(counter.get("model") == "sunset_laundrette", "Sunset Spin accepts the first order"):
		return false
	var approach: Vector3 = counter.approach
	if not await _walk(Vector3(game.player.global_position.x, approach.y, approach.z)) or not await _walk(approach):
		return false
	game.player.camera.on_foot(game.player.global_position, counter.point, true)
	for tick in 135:
		await physics_frame
		if game.interactions.current.get("id") == counter.id:
			break
	_tap(KEY_E)
	if not _check(menu.visible and menu._title.text == counter.title, "Open the recipient's counter"):
		return false
	_choose("work.finish")
	_tap(KEY_ENTER)
	await _ticks()
	await _shot("03-receipt")
	return _check(_order().is_empty(), "Hand the flowers to the recipient")


func _pedals(speed: float, pace: float, stop := false) -> void:
	var accelerate := not stop and speed < pace - .3
	var brake := stop or speed > pace + 1.15
	if accelerate != throttle:
		_down(KEY_W, accelerate)
		throttle = accelerate
	if brake != slowing:
		_down(KEY_S, brake)
		slowing = brake


func _steer(request: int) -> void:
	if request == steering:
		return
	if steering:
		_down(KEY_D if steering > 0 else KEY_A, false)
	if request:
		_down(KEY_D if request > 0 else KEY_A, true)
	steering = request


func _gap(at: Vector3, walking := false) -> bool:
	for i in 1150:
		if _clear(at, walking):
			return true
		await physics_frame
	return _check(false, "Wait for a safe opening in traffic")


func _clear(at: Vector3, walking: bool) -> bool:
	var traffic := game.district.motion
	for actor in traffic.actors:
		if not actor.active or actor.mode not in ["car", "bus"]:
			continue
		var gap: Vector3 = traffic.to_global(actor.at) - at
		if absf(gap.z) > 15. or absf(gap.x) > 55.:
			continue
		var speed: float = actor.forward.x * actor.speed
		var seconds := -gap.x / speed if absf(speed) > .05 else INF
		var horizon := 3.65 if walking else (3.3 if gap.z > -5.9 else 6.1)
		if absf(gap.x) < 10. or (seconds > 0 and seconds < horizon):
			return false
	return true


func _street(car: Car) -> bool:
	var finish := Shifts.point(_order().stops[2])
	var heading := car.global_basis.z.slide(Vector3.UP).normalized()
	var side := heading.cross(Vector3.UP)
	var turned := false
	var braking := false
	var waiting := 0
	var peak := 0.
	var struck := false
	if not await _gap(car.global_position):
		return false
	for tick in 3400:
		await physics_frame
		var speed := car.speed_kmh() / 3.6
		peak = maxf(peak, speed)
		var gap := finish - car.global_position
		var ahead := gap.dot(heading)
		if car.impact_recovery > .94 and not struck:
			struck = true
			print("CARGO_CONTACT ", tick, " at=", car.global_position, " speed=", speed)
			for participant in game.district.motion._contacts._local:
				if participant.actor.at.distance_to(car.global_position) < 10:
					print("  NEAR ", participant.actor.mode, " at=", participant.actor.at, " v=", participant.velocity)
		# The stock wagon faces east. Pull out and turn back across the
		# avenue at low speed before joining the westbound stream.
		if not turned:
			turned = -car.global_basis.z.dot(heading) > .85
			_steer(-1)
			_pedals(speed, 4.)
			continue
		var pace := minf(_pace(car, heading), 6.6 if ahead < 38. else 13.5)
		# The signal at the crossing uses the wall clock, including in
		# headless fixed-rate runs. Let the queue move on green.
		if not clock and speed < .35 and pace < 1. and not Signals.allows(0):
			waiting += 1
			if waiting > 480:
				break
			OS.delay_msec(80)
		# Pass the parked taxi, use the through lane beside the left-turn
		# queue, clear the Juniper and the Mesa, then pull up at the kerb.
		var lane := 3.8 if ahead > 13. else 0.
		if ahead < 91. and ahead > 55.:
			lane = .40
		var offset := gap.dot(side) - lane
		var target := clampf(offset * .30, -.53, .53) * smoothstep(1.6, 4.5, ahead)
		var error := target + car.global_basis.z.dot(side) + .24 * car.angular_velocity.y
		_steer(int(signf(error)) if absf(error) > .032 else 0)
		braking = braking or ahead < speed * speed / 17.5 + .55
		_pedals(speed, pace, braking)
		if braking and speed < .65:
			break
	_steer(0)
	_pedals(0., 0.)
	_down(KEY_SPACE, true)
	await _ticks(30)
	_down(KEY_SPACE, false)
	print("CARGO_STREET ", car.name, " parked=", car.global_position, " goal=", finish,
			" driven=", commerce._work._van._metres, " peak_kmh=", 3.6 * peak)
	return _check(turned and peak > 10 and car.global_position.distance_to(finish) < 2.
			and car.can_exit(), "Turn around, clear the parked Mesa and reach the unloading bay")

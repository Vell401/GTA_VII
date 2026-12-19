extends SceneTree

const Book := preload("res://scripts/game/jobs/job_book.gd")
const Jobs := preload("res://scripts/game/jobs/jobs.gd")
const Store := Book.Store

var folder := "res://.godot/book-check-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var errors: Array[String] = []
var orders: Array[String] = []
var screen := SubViewport.new()
var book := Book.new()
var store := Store.new()
var jobs := Jobs.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors.append(message)
		push_error(message)


func _click(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	screen.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	screen.push_input(event, true)
	event.pressed = false
	screen.push_input(event, true)


func _type(value: String) -> void:
	book._amount.text = value
	book._amount.text_changed.emit(value)


func _shot(id: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := screen.get_texture().get_image()
	_check(image.save_jpg("res://.godot/job-book-" + id + ".jpg", .96) == OK, "Save " + id)


func _run() -> void:
	screen.size = Vector2i(1280, 720)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var ui := Control.new()
	ui.theme = Book.S.theme()
	ui.size = screen.size
	screen.add_child(ui)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		var bg := TextureRect.new()
		bg.texture = load("res://assets/ui/pacific/overlook.png")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		Book.S.place(ui, bg, 0, 0, ui.size.x, ui.size.y)
	ui.add_child(book)
	book.command.connect(func(id: String): orders.append(id))
	paused = true
	await process_frame
	_check(store.open("test", "solo", folder) == OK and jobs.setup(Vector3.ZERO).is_empty(), "Start in temporary slot")
	_check(not book.visible and book.can_process(), "Hidden by default and works while paused")
	book.present(jobs.state(), store, true, true)
	await process_frame
	_check(book.visible and book.get_rect().size == ui.size and book.get_rect().encloses(book._page.get_rect()), "720p layout")
	_check(book._title.text == "Сторона Б" and book._reward.text.contains("240"), "Unpaid offer")
	_check(book._send.disabled and not book._amount.editable and book._max.disabled, "No overdraft")
	await _shot("offer")
	_click(book._primary)
	_check(orders == ["interact"], "Accept on site")
	book.present(jobs.state(), store, false, false)
	_click(book._primary)
	_check(orders == ["interact", "map"] and not book._other.visible, "Distant offer only shows directions")
	jobs.interact(Vector3.ZERO)
	book.present(jobs.state(), store, false, false)
	_check(book._status.text.contains("1  /  4"), "Step counter")
	_click(book._primary)
	var cancel_button := book._other.get_global_rect()
	_click(book._other)
	_check(orders.back() == "map" and book._confirm, "Confirmation required")
	_check(book._primary.get_global_rect().encloses(cancel_button), "Double clicking Cancel cannot confirm")
	await _shot("confirm")
	_click(book._primary)
	_check(not book._confirm and orders.size() == 3, "Keep task")
	_click(book._other)
	_click(book._other)
	_check(orders == ["interact", "map", "map", "cancel"], "Cancel only after confirmation")
	jobs.interact(jobs.place("records"))
	jobs.interact(jobs.place("hall"))
	book.present(jobs.state(), store, false, false)
	_click(book._primary)
	_check(orders.back() == "close" and not book._confirm, "Pursuit resumes without a destination")
	_check(store.complete_job("side_b", 240, "niko") == OK, "First receipt")
	jobs.setup(Vector3.ZERO, ["side_b"])
	book.present(jobs.state(), store, false, true)
	_check(book._title.text == "На бис" and book._contact.text.contains("Нико") and book._reward.text.contains("160"),
			"Second job and contact unlocked")
	_check(not book._amount.editable and book._max.disabled and book._send.disabled, "Vault locked when away from base")
	_click(book._max)
	_click(book._send)
	_check(store.balance() == 240 and store.vault() == 0, "Hidden transfer unavailable")
	await _shot("contact")
	book.present(jobs.state(), store, true, false)
	for value in ["-40", "241", "0", "0.5", "1a"]:
		_type(value)
		_check(book._send.disabled, "Invalid amount " + value)
	_type("120")
	_click(book._send)
	_click(book._send)
	_check(store.balance() == 120 and store.vault() == 120 and store.history().size() == 2, "Submit only once")
	_check(book._changes[0].text == "−120 $" and book._amount.text.is_empty(), "Receipt and cleared transfer")
	await _shot("transfer")
	_click(book._withdraw)
	_click(book._max)
	_check(book._amount.text == "120" and not book._send.disabled, "Select all from safe")
	book._amount.text_submitted.emit(book._amount.text)
	_check(store.balance() == 240 and store.vault() == 0 and book._changes[0].text == "+120 $", "Withdraw on Enter")
	_check(store.complete_job("encore", 160) == OK and jobs.setup(Vector3.ZERO, ["side_b", "encore"]).is_empty(), "Complete episode")
	book.present(jobs.state(), store, true, true)
	_check(book._balance.text == "400 $" and not book._other.visible, "Final receipt")
	_click(book._primary)
	_check(orders.back() == "replay", "Replay action")
	await _shot("done")
	jobs.replay()
	book.present(jobs.state(), store, true, true)
	_check(not book._reward.text.contains("$") and book._status.text == "ПОВТОР", "Replay does not promise another payout")
	_click(book._close)
	_check(orders.back() == "close", "Close action")
	var competing := Store.new()
	competing.open("test", "solo", folder)
	competing.transfer("concurrent", 1, true)
	_type("1")
	_click(book._send)
	_check(not store.last_error.is_empty() and book._feedback.text == store.last_error and book._amount.text == "1",
			"Failed transfer stays visible and uncommitted")
	screen.size = Vector2i(1920, 720)
	ui.size = screen.size
	await process_frame
	_check(book._page.get_global_rect().get_center() == ui.size * .5, "Center at wide aspect")
	book.hide()
	paused = false
	screen.free()
	var dir := DirAccess.open(folder)
	if dir:
		for file in dir.get_files():
			dir.remove(file)
		dir = null
		DirAccess.remove_absolute(folder)
	print("JOB_BOOK_CHECK ", JSON.stringify({"checks": checks, "errors": errors}))
	quit(0 if errors.is_empty() else 1)

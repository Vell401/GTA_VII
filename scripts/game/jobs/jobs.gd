extends RefCounted

## Ordered solo episode. The controller owns input, time, pursuit and persistence.
## Only a completed transition proposes a payment. Nothing is paid on a replay.
const FIRST_ID := "side_b"
const NEXT_ID := "encore"
const DATA := "res://scripts/game/jobs/marea_jobs.json"
const OFFER := -1
const RADIUS := 2.2

var _places := {}
var _jobs: Array = []
var _load_error := ""
var _current := 0
var _step := OFFER
var _paid := 0


func _init(path := DATA) -> void:
	var source := FileAccess.open(path, FileAccess.READ)
	if not source:
		_load_error = "Не удалось открыть задания · " + path
		return
	var json := JSON.new()
	if json.parse(source.get_as_text()) != OK:
		_load_error = "Строка %d · %s" % [json.get_error_line() + 1, json.get_error_message()]
		return
	_load_error = validate(json.data)
	if not _load_error.is_empty():
		return
	_jobs = json.data.jobs
	for name: String in json.data.places:
		var xyz: Array = json.data.places[name]
		_places[name] = Vector3(xyz[0], xyz[1], xyz[2])


static func _text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()


static func _integer(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and floorf(value) == value


static func _id(value: Variant) -> bool:
	return _text(value) and value.length() <= 64 and value == value.to_lower() and value.is_valid_ascii_identifier()


static func _fields(row: Dictionary, allowed: Array) -> String:
	for key in row:
		if key not in allowed:
			return "Неизвестное поле " + str(key)
	return ""


static func _validate_step(step: Variant, places: Dictionary) -> String:
	if not step is Dictionary:
		return "Нужен объект этапа."
	var issue := _fields(step, ["place", "caption", "text", "action", "radius", "pursuit"])
	if not issue.is_empty():
		return issue
	if not _id(step.get("place")) or (step.place != "home" and not places.has(step.place)):
		return "Неизвестное место " + str(step.get("place"))
	if not _text(step.get("caption")) or not _text(step.get("text")):
		return "Заполни caption и text."
	if not step.get("pursuit", false) is bool:
		return "Поле pursuit должно быть логическим."
	if step.get("pursuit", false):
		if step.has("action") or step.has("radius"):
			return "Во время погони действие у точки недоступно."
	elif not _text(step.get("action")):
		return "Нужна подпись действия в action."
	var radius: Variant = step.get("radius", RADIUS)
	if not (radius is int or radius is float) or not is_finite(radius) or radius <= 0 or radius > 5:
		return "Радиус действия должен быть больше нуля и не превышать 5 м."
	return ""


static func validate(data: Variant) -> String:
	if not data is Dictionary or not data.get("places") is Dictionary or not data.get("jobs") is Array or data.jobs.is_empty():
		return "Нужны словарь places и непустой массив jobs."
	var error := _fields(data, ["places", "jobs"])
	if not error.is_empty():
		return error
	for id in data.places:
		var xyz: Variant = data.places[id]
		if not _id(id) or id == "home" or not xyz is Array or xyz.size() != 3:
			return "Проверь имя и координаты XYZ точки " + str(id)
		for v in xyz:
			if not (v is float or v is int) or not is_finite(v) or absf(v) > 13000:
				return "Некорректная координата точки " + id
	var seen := {}
	for i in data.jobs.size():
		var job: Variant = data.jobs[i]
		var prefix := "jobs[%d] · " % i
		if not job is Dictionary or not _id(job.get("id")) or seen.has(job.id):
			return prefix + "Нужен уникальный ID дела."
		seen[job.id] = true
		error = _fields(job, ["id", "title", "reward", "result", "contact", "contact_name", "offer", "steps"])
		if not error.is_empty():
			return prefix + error
		if not _text(job.get("title")) or not _text(job.get("result")):
			return prefix + "Заполни title и result."
		if not _integer(job.get("reward")) or job.reward <= 0 or job.reward > 100000000:
			return prefix + "Нужна целая положительная награда до 100 000 000."
		if job.has("contact") or job.has("contact_name"):
			if not _id(job.get("contact")) or not _text(job.get("contact_name")):
				return prefix + "Укажи ID контакта contact и имя contact_name."
		if not job.get("steps") is Array or job.steps.is_empty():
			return prefix + "Добавь хотя бы один этап в steps."
		for j in range(OFFER, job.steps.size()):
			var step: Variant = job.get("offer") if j == OFFER else job.steps[j]
			var label := prefix + ("offer" if j == OFFER else "steps[%d]" % j) + " · "
			error = _validate_step(step, data.places)
			if not error.is_empty():
				return label + error
			if step.get("pursuit", false):
				if j < 1 or j + 1 == job.steps.size() or job.steps[j - 1].get("pursuit", false) or job.steps[j - 1].place != step.place:
					return label + "Погоня должна следовать за действием на том же месте. После неё нужен ещё один этап."
				if not data.places.has("witness"):
					return label + "Укажи позицию свидетеля в places.witness."
	return ""


func ids() -> Array[String]:
	var result: Array[String] = []
	for job: Dictionary in _jobs:
		result.append(job.id)
	return result


func place(id: String) -> Vector3:
	return _places.get(id, Vector3.INF)


func move_home(at: Vector3) -> void:
	if at.is_finite():
		_places.home = at


## Accept JSON numbers on restore. A player always respawns by the camper,
## so a chase must start at its pickup again, never end at the spawn point.
func setup(home: Vector3, completed: Array = [], saved: Dictionary = {}) -> String:
	if not _load_error.is_empty():
		return _load_error
	if not home.is_finite():
		return "Неверное место старта."
	var paid := 0
	while paid < _jobs.size() and _jobs[paid].id in completed:
		paid += 1
	if paid != completed.size():
		return "Список пройденных дел не совпадает с порядком эпизода."
	var position := OFFER
	if not saved.is_empty():
		if paid == _jobs.size() or saved.size() != 2 or saved.get("id") != _jobs[paid].id or not _integer(saved.get("step")):
			return "Контрольная точка не относится к текущему делу."
		var steps: Array = _jobs[paid].steps
		if saved.step < 0 or saved.step >= steps.size():
			return "Нет этапа %s в деле %s." % [saved.step, saved.id]
		position = int(saved.step)
		if steps[position].get("pursuit", false):
			position -= 1
	_places.home = home
	_paid = paid
	_current = paid
	_step = position
	return ""


func _stage() -> String:
	if _current >= _jobs.size():
		return "done"
	if _step == OFFER:
		return "offer"
	return "pursuit" if _jobs[_current].steps[_step].get("pursuit", false) else "task"


func _target() -> Dictionary:
	var job: Dictionary = _jobs[_current]
	return job.offer if _step == OFFER else job.steps[_step]


func state() -> Dictionary:
	var stage := _stage()
	var finished := stage == "done"
	var target := {} if finished else _target()
	var job: Dictionary = {} if finished else _jobs[_current]
	var repeat := _current < _paid
	var contact := {}
	for i in range(_paid - 1, -1, -1):
		if _jobs[i].has("contact"):
			contact = _jobs[i]
			break
	return {"id": job.get("id", ""), "title": job.get("title", "Эпизод завершён"), "stage": stage,
			"caption": target.get("caption", ""), "text": target.get("text", ""), "action": target.get("action", ""),
			"place": target.get("place", ""), "at": place(target.get("place", "")),
			"radius": float(target.get("radius", RADIUS)),
			"reward": 0 if repeat else int(job.get("reward", 0)), "contact": contact.get("contact", ""),
			"contact_name": contact.get("contact_name", ""), "step": _step + 1,
			"steps": job.get("steps", []).size(), "replay": repeat}


func checkpoint() -> Dictionary:
	if _step == OFFER or _current < _paid:
		return {}
	return {"id": _jobs[_current].id, "step": _step}


func can_interact(at: Vector3) -> bool:
	if not at.is_finite() or _stage() not in ["offer", "task"]:
		return false
	var target := _target()
	var offset := at - place(target.place)
	return absf(offset.y) <= 1.0 and Vector2(offset.x, offset.z).length() <= target.get("radius", RADIUS)


func _event(kind: String, text := "") -> Dictionary:
	var job: Dictionary = _jobs[_current] if _current < _jobs.size() else {}
	var pay := kind == "completed" and _current >= _paid
	return {"event": kind, "id": job.get("id", ""), "text": text, "replay": _current < _paid,
			"reward": int(job.reward) if pay else 0, "contact": job.get("contact", "") if pay else "",
			"contact_name": job.get("contact_name", "") if pay else ""}


func interact(at: Vector3) -> Dictionary:
	if not can_interact(at):
		return _event("none")
	var job: Dictionary = _jobs[_current]
	_step += 1
	if _step == job.steps.size():
		var event := _event("completed", "Повтор завершён." if _current < _paid else job.result)
		_current += 1
		_paid = maxi(_paid, _current)
		_step = OFFER
		return event
	return _event("pursuit" if _stage() == "pursuit" else ("started" if _step == 0 else "advanced"))


func pursuit(escaped: bool) -> Dictionary:
	if _stage() != "pursuit":
		return _event("none")
	if not escaped:
		_step = OFFER
		return _event("failed", "Патруль задержал тебя. Попробуй снова.")
	_step += 1
	return _event("advanced", "Патруль отстал.")


func cancel() -> Dictionary:
	if _step == OFFER:
		return _event("none")
	_step = OFFER
	return _event("cancelled", "Дело отменено. Можно начать заново.")


func replay() -> Dictionary:
	if _step != OFFER or _paid == 0:
		return _event("none")
	_current = 0
	return _event("offer", "Повтор эпизода без повторной выплаты.")

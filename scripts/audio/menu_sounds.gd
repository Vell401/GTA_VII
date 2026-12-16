extends Node

## Mechanical detents. Menus stay responsive while the simulation is paused.
const Sounds := preload("res://scripts/audio/sounds.gd")
const LEVELS := {"browse": -25.0, "open": -19.0, "close": -21.0, "accept": -17.5,
		"place": -21.0, "undo": -23.0, "save": -19.0}
var _last := -100
var _turn := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func cue(id: String) -> void:
	var now := Time.get_ticks_msec()
	if id == "browse" and now - _last < 78:
		return
	_last = now
	_turn = (_turn + 1) % 3
	var sound := Sounds.one(self, "ui_" + id, LEVELS[id], .975 + .025 * _turn, &"Master")
	sound.process_mode = Node.PROCESS_MODE_ALWAYS

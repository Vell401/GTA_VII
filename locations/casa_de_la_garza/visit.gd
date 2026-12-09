extends Node3D

const Visitor := preload("res://scripts/player/visitor.gd")
const Lighting := preload("res://scripts/world/coastal_lighting.gd")
const Site := preload("res://locations/casa_de_la_garza/scripts/site.gd")
const Controls := "Каса-де-ла-Гарса   ·   WASD ходьба   ·   E действие   ·   F полёт   ·   L свет   ·   Tab подсказки"
const GATE := Vector3(0, .08, 43)

@onready var villa := $Villa
@onready var visitor: Visitor = $Visitor
@onready var hud: CanvasLayer = $HUD
@onready var lighting: Lighting = $CoastalLighting


func _ready() -> void:
	# The villa supplies its courtyard floor and excavated rooms. Surround only its outer edges.
	_ground(Vector3(0, -.26, 48.5), Vector3(108, .5, 23), Color("#b2a288"))
	_ground(Vector3(0, -.26, -48.5), Vector3(108, .5, 23), Color("#889178"))
	for side in [-1, 1]:
		_ground(Vector3(side * 48.5, -.26, 0), Vector3(11, .5, 74), Color("#8d9074"))
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color("#776550")
	Site.build_cut(villa, soil, func(_x: float, _z: float, _y: float) -> Color: return Color.WHITE)
	visitor.bounds = Rect2(-53.5, -59.5, 107, 119)
	visitor.minimum_flight_y = -7.0
	visitor.minimum_landing_y = -12.0
	visitor.viewpoint_count = 0
	visitor.land_at(GATE, Vector3(0, 1.7, 18))
	villa.visitor = visitor
	visitor.interaction_requested.connect(villa.interact.bind(visitor))
	visitor.lighting_toggled.connect(func() -> void: _set_evening(not lighting.evening))
	visitor.hud_toggled.connect(func() -> void: hud.visible = not hud.visible)
	lighting.follow(visitor.camera, [], null)
	_set_evening("--evening" in OS.get_cmdline_user_args())


func _set_evening(active: bool) -> void:
	lighting.set_evening(active)
	villa.set_evening(active)


func _process(_delta: float) -> void:
	if visitor.position.y < -11.0:
		visitor.land_at(GATE, Vector3(0, 1.7, 18))
	if hud.visible:
		var hint: String = "" if visitor.flying else villa.interaction_hint(visitor)
		$HUD/Hint.text = Controls if hint.is_empty() else Controls + "\n" + hint


func _ground(center: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .92
	mesh.material = material
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.position = center
	add_child(surface)
	var support := StaticBody3D.new()
	surface.add_child(support)
	var box := BoxShape3D.new()
	box.size = size
	var collision := CollisionShape3D.new()
	collision.shape = box
	support.add_child(collision)

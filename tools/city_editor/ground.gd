extends Node3D

const Cut := preload("res://scripts/roads/portal_ground.gd")
const HarborProfile := preload("res://locations/juniper_quay/harbor_profile.gd")
const LEVEL := -.035
var material := ShaderMaterial.new()
var _plane := PlaneMesh.new()
var _ground := MeshInstance3D.new()
var _body := StaticBody3D.new()
var _collider := CollisionShape3D.new()
var _holes: Array = []


func _ready() -> void:
	name = "ConstructionGround"
	position.y = LEVEL
	material.shader = preload("res://shaders/city_editor_ground.gdshader")
	_plane.size = Vector2(26000,26000)
	_plane.material = material
	_ground.mesh = _plane
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	_body.name = "GroundCollision"
	_body.set_meta("editor_ground", true)
	_body.add_child(_collider)
	add_child(_body)
	_collider.shape = WorldBoundaryShape3D.new()


func refresh(layout: Variant, basins: Array[Transform3D] = []) -> void:
	var openings: Array = layout.ground_openings(LEVEL)
	for basin: Transform3D in basins:
		openings.append_array(HarborProfile.cuts(basin))
	if _holes == openings:
		return
	_holes = openings
	_ground.mesh = Cut.build(openings, _plane)
	_collider.shape = WorldBoundaryShape3D.new() if openings.is_empty() else _ground.mesh.create_trimesh_shape()

extends Node3D

const Cut := preload("res://scripts/roads/portal_ground.gd")
const Shoreline := preload("res://scripts/roads/shoreline.gd")
const HarborProfile := preload("res://locations/juniper_quay/harbor_profile.gd")
const Terrain := preload("res://scripts/terrain/terrain.gd")
const TerrainMesh := preload("res://scripts/terrain/terrain_mesh.gd")
const LEVEL := -.035
var material := ShaderMaterial.new()
var _plane := PlaneMesh.new()
var _ground := MeshInstance3D.new()
var _body := StaticBody3D.new()
var _collider := CollisionShape3D.new()
var _holes: Array = []
var _estates: Array[Transform3D] = []
var _banks: Array = []
var _terrain_mesh := TerrainMesh.new()
var _tiles := _terrain_mesh.tiles
var _cuts := {}
var _walls: Array[Node3D] = []
var _field: Terrain


func _init() -> void:
	name = "ConstructionGround"
	position.y = LEVEL
	material.shader = preload("res://shaders/city_editor_ground.gdshader")
	_plane.size = Vector2(26000,26000)
	_plane.material = material
	_ground.name = "GroundPlane"
	_ground.mesh = _plane
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	_body.name = "GroundCollision"
	_body.set_meta("editor_ground", true)
	_collider.name = "Surface"
	_body.add_child(_collider)
	add_child(_body)
	_collider.shape = WorldBoundaryShape3D.new()


func height_at(x: float, z: float) -> float:
	return _field.height_at(x, z) if _field else 0.0


## Keep these poses through temporary brush previews as well as plan edits.
func set_estates(poses: Array[Transform3D]) -> bool:
	if _estates == poses:
		return false
	_estates = poses
	return true


func refresh(layout: Variant, basins: Array[Transform3D] = [], terrain: Array = [], preview: Node3D = null) -> void:
	var openings: Array = layout.ground_openings(LEVEL)
	for pose in _estates:
		openings.append(preload("res://locations/casa_de_la_garza/scripts/site.gd").opening(pose))
	for basin: Transform3D in basins:
		openings.append_array(HarborProfile.cuts(basin))
	var banks := Shoreline.banks(layout, basins)
	var field := Terrain.new(layout, terrain, basins)
	# Seed a fresh world only. The usual edit comparison also invalidates
	# stale blocks if the preview preceded a road, brush or shore change.
	var previous := _field
	if not previous and is_instance_valid(preview) and not preview._tiles.is_empty():
		_terrain_mesh.copy_from(preview._terrain_mesh, self, material)
		previous = preview._field
		_cuts = preview._cuts
	var dirty := field.changes(previous)
	var clips := TerrainMesh.local_cuts(field.active, openings)
	for key: Vector2i in clips:
		if clips[key] != _cuts.get(key):
			dirty[key] = true
	for key: Vector2i in _cuts:
		if not clips.has(key):
			dirty[key] = true
	_cuts = clips
	material.set_shader_parameter("sculpted_ground", not terrain.is_empty())
	var rebuild := _holes != openings or _banks != banks
	if _terrain_mesh.rebuild(self, field, dirty, clips, material) or previous != _field:
		rebuild = true
	_refresh_edges(field, dirty)
	_field = field
	if not rebuild:
		return
	_holes = openings
	preload("res://scripts/terrain/shore_water.gd").apply(self, material, field.island)
	_banks = banks
	var holes := TerrainMesh.footprints(_tiles)
	holes.append_array(openings)
	_ground.mesh = Cut.build(holes, _plane, banks, LEVEL)
	_collider.shape = WorldBoundaryShape3D.new() if holes.is_empty() else _ground.mesh.create_trimesh_shape()


func _refresh_edges(field: Terrain, dirty: Dictionary) -> void:
	if field.edges.is_empty() and _walls.is_empty():
		return
	var next: Array[Node3D] = []
	for i in field.edges.size():
		var edge := field.edges[i]
		if i < _walls.size() and _field.edges[i] == edge and not edge.tiles.any(func(key: Vector2i) -> bool: return dirty.has(key)):
			next.append(_walls[i])
			continue
		if i < _walls.size(): _walls[i].free()
		# The exposed surface closes over the recessed terrain profile. In the
		# positive normal (-dz, dx) the wall cap reaches d=2, the slopes reach
		# width+1.5. Both use the same height before this edge and inherit LEVEL.
		var builder := load("res://scripts/terrain/terrain_edges.gd") as GDScript
		var node: Node3D = builder.build(edge.row, field.height_at.bind(edge.order))
		node.name = "TerrainEdge_%03d" % (i + 1)
		add_child(node)
		next.append(node)
	for i in range(next.size(), _walls.size()):
		_walls[i].free()
	_walls = next


## Bake only ordinary nodes and resources. No editor scripts or city document
## need to run when the resulting district is instanced in another scene.
static func export_terrain(root: Node3D, layout: Variant, basins: Array[Transform3D], terrain: Array,
		estates: Array[Transform3D] = []) -> void:
	if terrain.is_empty() and estates.is_empty():
		return
	var generated: Node3D = load("res://tools/city_editor/ground.gd").new()
	generated.set_estates(estates)
	generated.refresh(layout, basins, terrain)
	generated.material.set_shader_parameter("show_grid", false)
	var baked := Node3D.new()
	baked.name = "Terrain"
	baked.position.y = LEVEL
	root.add_child(baked)
	baked.owner = root
	for child in generated.get_children():
		generated.remove_child(child)
		baked.add_child(child)
	generated.free()
	_assign_owner(baked, root)


static func _assign_owner(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_assign_owner(child, root)

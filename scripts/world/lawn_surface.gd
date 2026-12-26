extends MeshInstance3D

const Styles := preload("res://scripts/world/paving_styles.gd")
const Wear := preload("res://scripts/world/lawn_wear.gd")
const Scatter := preload("res://tools/surfaces/lawn_studies/scatter.gd")

## Export the planting recipe. The runtime generates the blades only after this
## surface enters a world, including when a district is packed in headless mode.
@export_storage var planting: Dictionary = {}
@export_storage var footpaths: Array[Dictionary] = []
var _prepared := false
var streamed := false


func _ready() -> void:
	if not planting.is_empty() and not _prepared and not streamed:
		_grow()


## Worn plots bake a mask on entry. Catalogue lots can also require rescaling.
func can_stream() -> bool:
	return not _prepared and not planting.is_empty() and footpaths.is_empty() \
			and is_equal_approx(planting.pose.basis.x.length(), 1.0)


func prepare_cover(covers: Array[Scatter.Cover]) -> void:
	if streamed or not can_stream():
		return
	var style := Styles.Park if planting.id == "lawn" else Styles.Clover
	covers.append_array(style.prepare(self, planting))
	_prepared = true


## The editor and the session can draw the same immutable instance buffers.
## Repainting or moving a path replaces the batches on that surface only.
func use_cover(source: MeshInstance3D) -> void:
	if not source.is_node_ready() or planting != source.planting or footpaths != source.footpaths:
		return
	if source.streamed:
		# The two cameras can be kilometres apart.
		return
	for child in source.get_children():
		if child.has_meta(&"lawn_vegetation"):
			add_child(child.duplicate(0))
	set_surface_override_material(0, source.get_surface_override_material(0))
	_prepared = true


func configure(host: Dictionary, paths: Array[Dictionary]) -> void:
	if not Styles.is_lawn(host.id):
		clear_planting()
		return
	var seed_data := {}
	var relevant: Array[Dictionary] = []
	for key: String in ["id", "pose", "ring", "indices", "bounds"]:
		seed_data[key] = host[key]
	var bounds: AABB = host.pose * host.bounds
	bounds = bounds.grow(Wear.HEIGHT_LIMIT)
	for path in paths:
		if bounds.intersects(path.pose * path.bounds):
			relevant.append({"id": path.id, "pose": path.pose, "controls": path.controls,
					"width": path.width, "bounds": path.bounds})
	if planting == seed_data and footpaths == relevant: return
	planting = seed_data
	footpaths = relevant
	if is_inside_tree(): _grow()


func clear_planting() -> void:
	if planting.is_empty(): return
	planting = {}
	footpaths = []
	if is_inside_tree(): _grow()


func release_cover() -> void:
	for child in get_children():
		if child.has_meta(&"lawn_vegetation"): child.free()


func _grow() -> void:
	# A live edit takes ownership immediately, invalidating any old job.
	streamed = false
	release_cover()
	# A game batch may already own the ground when this plot enters the tree.
	if mesh:
		set_surface_override_material(0, null)
	if planting.is_empty(): return
	var row := planting.duplicate()
	var pose: Transform3D = row.pose
	var metres := pose.basis.x.length()
	if not is_equal_approx(metres, 1.0):
		# Scaling a catalogue lot changes its acreage. Keep each grass blade in metres.
		var resize := Transform3D.IDENTITY.scaled(Vector3.ONE * metres)
		row.ring = resize * (row.ring as PackedVector3Array)
		row.bounds = resize * (row.bounds as AABB)
		row.pose = pose.orthonormalized()
	var wear := Wear.bake(row, footpaths)
	if wear: row.wear = wear
	if row.id == "lawn":
		Styles.Park.apply(self, row)
	else:
		Styles.Clover.apply(self, row)
	if not is_equal_approx(metres, 1.0):
		for child in get_children():
			if child.has_meta(&"lawn_vegetation"):
				(child as Node3D).transform = (child as Node3D).transform.scaled(Vector3.ONE / metres)
	if wear:
		var ground := get_active_material(0).duplicate() as ShaderMaterial
		wear.bind_ground(ground)
		ground.set_shader_parameter("worn_lawn_uv_metres", metres)
		set_surface_override_material(0, ground)

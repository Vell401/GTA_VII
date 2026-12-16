extends RefCounted

## All quay dimensions are in metres. Only the surveyed straight bank is a
## construction edge; the natural slopes elsewhere in the bay remain intact.
const Harbor := preload("res://locations/juniper_quay/harbor_profile.gd")
const Layout := preload("res://scripts/roads/kit_layout.gd")
const WATER_LEVEL := -1.05
const CHANNEL_HALF := 7.0
const REACH := 12.0


static func dock(id: String, cursor: Vector3, basins: Array[Transform3D]) -> Dictionary:
	var spec: Dictionary = Layout.Parts.PARTS.get(id, {})
	var canal: bool = spec.get("ports", []).size() >= 2 and spec.ports[0].profile == "canal"
	if not canal and not spec.has("sea_edge"):
		return {}
	var distance := REACH
	var result := {}
	for basin in basins:
		var local := basin.affine_inverse() * cursor
		var scale_x := basin.basis.x.length()
		var gap := absf(local.z - Harbor.SHORE[2].y) * scale_x
		var half := CHANNEL_HALF if canal else float(spec.sea_edge[0]) * .5
		if gap > distance or local.x < Harbor.SHORE[2].x + half / scale_x or local.x > Harbor.SHORE[3].x - half / scale_x:
			continue
		var face := basin.basis.orthonormalized()
		var position := basin * Vector3(local.x, 0, Harbor.SHORE[2].y) - Vector3.UP * WATER_LEVEL
		if canal:
			face = face.rotated(Vector3.UP, PI / 2)
			position -= face * Layout.point(spec.ports[0].at)
		else:
			position -= face * Vector3(half, 0, spec.sea_edge[1])
		result = {"pose": Transform3D(face, position)}
		distance = gap
	return result


static func openings(layout: Layout, basin: Transform3D) -> PackedVector2Array:
	var mouths := PackedVector2Array()
	var inverse := basin.affine_inverse()
	for port: Dictionary in layout.open_ports:
		if port.profile == "canal":
			var pose: Transform3D = inverse * port.pose
			_add_mouth(mouths, pose, CHANNEL_HALF)
	for piece in layout.pieces:
		var spec: Dictionary = Layout.Parts.PARTS.get(piece.id, {})
		if not spec.has("sea_edge"):
			continue
		var half := float(spec.sea_edge[0]) * .5
		var center := Vector3(half, 0, spec.sea_edge[1])
		var outward := Transform3D(Basis(Vector3.UP, -PI / 2), center)
		_add_mouth(mouths, inverse * piece.pose * outward, half)
	mouths.sort()
	return mouths


## Close only exposed ends of the excavation. A connection to another section
## or to the bay removes the retaining face and its collider together.
static func banks(layout: Layout, basins: Array[Transform3D]) -> Array:
	var walls := []
	for port: Dictionary in layout.open_ports:
		var pose: Transform3D = port.pose
		if port.profile == "canal" and not _at_sea(pose, basins):
			walls.append([pose * Vector3(0, -4.25, -CHANNEL_HALF), pose * Vector3(0, -4.25, CHANNEL_HALF)])
		if port.profile in ["quay_start", "quay_end"]:
			var owner := layout.pieces[port.piece]
			var edge: Array = Layout.Parts.PARTS[owner.id].sea_edge
			var axis: Vector3 = owner.pose.basis.z
			var foot := pose.origin - Vector3.UP * 4.25
			walls.append([foot + axis * 3, foot + axis * float(edge[1])])
	for piece in layout.pieces:
		var edge: Array = Layout.Parts.PARTS.get(piece.id, {}).get("sea_edge", [])
		if not edge.is_empty():
			var pose: Transform3D = piece.pose
			var center := Vector3(float(edge[0]) * .5, 0, edge[1])
			if not _at_sea(pose * Transform3D(Basis(Vector3.UP, -PI / 2), center), basins):
				walls.append([pose * Vector3(0, -4.25, edge[1]), pose * Vector3(edge[0], -4.25, edge[1])])
	return walls


static func _at_sea(pose: Transform3D, basins: Array[Transform3D]) -> bool:
	for basin in basins:
		var local := basin.affine_inverse() * pose
		if _on_bank(local):
			return true
	return false


static func _on_bank(pose: Transform3D) -> bool:
	var at := pose * (Vector3.UP * WATER_LEVEL)
	return absf(at.z - Harbor.SHORE[2].y) <= .035 and absf(at.y) <= .035 and pose.basis.x.normalized().z >= .99999 \
			and at.x >= Harbor.SHORE[2].x and at.x <= Harbor.SHORE[3].x


static func _add_mouth(mouths: PackedVector2Array, pose: Transform3D, half_width: float) -> void:
	if not _on_bank(pose):
		return
	var half := half_width * pose.basis.z.length()
	var left := maxf(Harbor.SHORE[2].x, pose.origin.x - half)
	var right := minf(Harbor.SHORE[3].x, pose.origin.x + half)
	if right > left:
		mouths.append(Vector2(left, right))

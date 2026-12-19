extends RefCounted

## A broad phase only. Callers still test the original 3D geometry in
## document order, so equally close candidates keep the same priority.
const CELL := 64.0
const MAX_CELLS_PER_ITEM := 1024
var _cells := {}
var _all: Array[Dictionary] = []
var _empty: Array[Dictionary] = []
var _linear := false


static func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func insert(item: Dictionary, area: AABB) -> void:
	_all.append(item)
	if _linear:
		return
	# A user-drawn surface can span the whole map. Bound index memory
	# even for a single very large polygon without clipping its guides.
	if maxf(area.size.x, area.size.z) > CELL * MAX_CELLS_PER_ITEM:
		_linear = true
		_cells.clear()
		return
	var first := _cell(area.position)
	var last := _cell(area.end)
	if (last.x - first.x + 1) * (last.y - first.y + 1) > MAX_CELLS_PER_ITEM:
		_linear = true
		_cells.clear()
		return
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			if not _cells.has(key):
				var bucket: Array[Dictionary] = []
				_cells[key] = bucket
			_cells[key].append(item)


func near(point: Vector3) -> Array[Dictionary]:
	return _all if _linear else _cells.get(_cell(point), _empty)

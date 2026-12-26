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


func insert(item: Dictionary, area: AABB, order := Callable()) -> void:
	if order.is_valid():
		_all.insert(_all.bsearch_custom(item, order), item)
	else:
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
			var cell: Array[Dictionary] = _cells[key]
			if order.is_valid():
				cell.insert(cell.bsearch_custom(item, order), item)
			else:
				cell.append(item)


## The caller supplies the original item and bounds from insert(). Rebuild
## after a linear fallback so removing a map-sized plot restores the grid.
func remove(item: Dictionary, area: AABB) -> bool:
	if _linear:
		return false
	_all.erase(item)
	var first := _cell(area.position)
	var last := _cell(area.end)
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var key := Vector2i(x, z)
			var cell: Array[Dictionary] = _cells[key]
			cell.erase(item)
			if cell.is_empty():
				_cells.erase(key)
	return true


func near(point: Vector3) -> Array[Dictionary]:
	return _all if _linear else _cells.get(_cell(point), _empty)

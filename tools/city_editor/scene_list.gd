extends RefCounted

## A scene row depends on the catalogue ID and road title, never on a pose.
## Store one descriptor per repeated model. Closed groups need only a
## disclosure arrow, not thousands of hidden native TreeItems.
const KINDS := ["road", "object", "surface"]
var _document := 0
var _revisions := [-1, -1, -1]
var _items := [[], [], []]
var _query := ""
var groups := {}
var _pending := {}
var _rows := {}


func _changed(doc, kind: int, revision: int) -> bool:
	if _revisions[kind] == revision:
		return false
	_revisions[kind] = revision
	var source: Array = doc._rows(KINDS[kind])
	var next: Array[Dictionary] = []
	var templates := {}
	for i in source.size():
		var id: String = source[i].id
		if kind == 0 or not templates.has(id):
			# Two roads with one ID can have distinct profiles or station names.
			var item: Dictionary = doc.entry(KINDS[kind], i)
			templates[id] = {"id": id, "name": item.name, "category": item.category,
					"search": (str(item.name) + " " + id).to_lower()}
		next.append(templates[id])
	if next == _items[kind]:
		return false
	_items[kind] = next
	return true


func update(doc, query: String) -> bool:
	var changed: bool = _document != doc.get_instance_id()
	if changed:
		_document = doc.get_instance_id()
		_revisions.fill(-1)
	var revisions := [doc.road_revision, doc.object_revision, doc.surface_revision]
	for kind in KINDS.size():
		if _changed(doc, kind, revisions[kind]):
			changed = true
	if not changed and query == _query:
		return false
	_query = query
	groups.clear()
	_pending.clear()
	_rows.clear()
	for kind in KINDS.size():
		var items: Array = _items[kind]
		for index in items.size():
			var item: Dictionary = items[index]
			if query.is_empty() or item.search.contains(query):
				groups.get_or_add(item.category, []).append(Vector2i(kind, index))
	return true


func attach(group: TreeItem, category: String) -> void:
	group.set_text(1, str(groups[category].size()))
	_pending[category] = group
	group.create_child()
	if not group.collapsed:
		_fill(category)


func expanded(group: TreeItem) -> void:
	if not group.collapsed:
		var category: Variant = group.get_metadata(1)
		if _pending.get(category) == group:
			_fill(category)


func _fill(category: String) -> void:
	var group: TreeItem = _pending[category]
	_pending.erase(category)
	var row := group.get_first_child()
	for key: Vector2i in groups[category]:
		var item: Dictionary = _items[key.x][key.y]
		if not row:
			row = group.create_child()
		row.set_text(0, item.name)
		row.set_metadata(0, {"kind": KINDS[key.x], "index": key.y})
		row.set_selectable(1, false)
		row.set_tooltip_text(0, "%s   ·   %d" % [item.id, key.y + 1])
		_rows[key] = row
		row = null


func select(tree: Tree, selection: Dictionary) -> void:
	var row: TreeItem
	if not selection.is_empty():
		var key := Vector2i(KINDS.find(selection.kind), selection.index)
		if key.x >= 0 and key.y >= 0 and key.y < _items[key.x].size():
			var item: Dictionary = _items[key.x][key.y]
			if _pending.has(item.category) and (_query.is_empty() or item.search.contains(_query)):
				_fill(item.category)
			row = _rows.get(key)
	if not row:
		if tree.get_selected():
			tree.deselect_all()
		return
	if row.is_selected(0) and tree.get_selected() == row and not row.get_parent().collapsed:
		return
	if not row.is_selected(0) or tree.get_selected() != row:
		row.select(0)
	row.get_parent().collapsed = false
	tree.scroll_to_item(row)

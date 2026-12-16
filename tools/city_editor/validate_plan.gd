extends SceneTree

const Document := preload("res://tools/city_editor/document.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("CITY_PLAN_ERROR Укажи путь к JSON после --")
		quit(2)
		return
	var doc := Document.new()
	var error := doc.load_json(args[0])
	if error != OK:
		printerr("CITY_PLAN_ERROR ", error_string(error), " ", doc.load_problem)
		quit(1)
		return
	var problems := route_problems(doc)
	if not problems.is_empty():
		for problem in problems:
			printerr("CITY_PLAN_ERROR ", problem)
		quit(1)
		return
	print("CITY_PLAN_OK ", JSON.stringify({"roads": doc.layout.pieces.size(), "objects": doc.objects.size(),
			"surfaces": doc.surfaces.size(), "terrain": doc.terrain.size(), "plantings": doc.plantings.size(),
			"routes": doc.routes.size(), "traffic": doc.presentation.get("traffic", false)}))
	quit()


## Editing is allowed to temporarily break a route. Only the standalone
## validator requires every itinerary to traverse the current road network.
static func route_problems(doc: Document) -> PackedStringArray:
	var problems := PackedStringArray()
	if doc.routes.is_empty():
		return problems
	var network := Document.RouteNetwork.new()
	network.build(doc.layout, doc.objects)
	for i in doc.routes.size():
		var row := doc.routes[i]
		var route := network.resolve(row)
		if not route.ok:
			var title: String = row.get("name", "")
			if title.is_empty():
				title = row.get("id", row.mode)
			problems.append("routes[%d] «%s» · %s" % [i, title, route.error])
	return problems

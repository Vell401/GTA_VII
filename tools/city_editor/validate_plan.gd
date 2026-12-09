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
	print("CITY_PLAN_OK ", JSON.stringify({"roads": doc.layout.pieces.size(), "objects": doc.objects.size(), "surfaces": doc.surfaces.size()}))
	quit()

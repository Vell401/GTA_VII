extends Control

const Editor := preload("res://tools/city_editor/city_editor.gd")
const STUDIES := [
	null,
	preload("res://tools/surfaces/lawn_studies/park_tuft/variant.gd"),
	preload("res://tools/surfaces/lawn_studies/clover_court/variant.gd"),
	preload("res://tools/surfaces/lawn_studies/coastal_meadow/variant.gd"),
]
const CAMERAS := [
	[Vector3(-26.5, 1.8, 10.15), Vector3(-25.10, .18, 12.15)],
	[Vector3(-24, 1.8, 7.7), Vector3(-23.6, .35, 14.7)],
	[Vector3(-37, 8.3, 5), Vector3(-24.8, .25, 16.15)],
]

@onready var editor: Editor = $CityEditor
@onready var styles: OptionButton = %Styles
@onready var views: OptionButton = %Views
var _flat := ShaderMaterial.new()


func _ready() -> void:
	editor.command("paving_example")
	editor.shell.hide()
	editor.set_process_input(false)
	editor.canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Choices.theme = editor.shell.theme
	_flat.shader = preload("res://shaders/courtyard_turf.gdshader")
	_flat.set_shader_parameter("tint", Color("#63885c"))
	_flat.set_shader_parameter("albedo_map", preload("res://assets/surfaces/grass_albedo.jpg"))
	_flat.set_shader_parameter("normal_map", preload("res://assets/surfaces/grass_normal.jpg"))
	_flat.set_shader_parameter("blade_map", preload("res://assets/surfaces/courtyard_turf_blades.png"))
	_flat.set_shader_parameter("soil_map", preload("res://assets/surfaces/sand_albedo.jpg"))
	for title in ["Прежний плоский газон", "Городской сквер", "Клеверный двор", "Прибрежный луг"]:
		styles.add_item(title)
	for title in ["Вблизи", "С тротуара", "Двор сверху"]:
		views.add_item(title)
	styles.item_selected.connect(show_style)
	views.item_selected.connect(show_view)
	show_style(1)
	show_view(1)


func show_style(index: int) -> void:
	for i in editor.doc.surfaces.size():
		var row := editor.doc.surfaces[i]
		if not Editor.Document.Paving.Styles.is_lawn(row.id): continue
		var patch := editor.doc.node_for("surface", i) as Editor.Document.Paving.LawnSurface
		patch.clear_planting()
		var current := patch.get_node_or_null("Study") as MeshInstance3D
		if current:
			patch.layers = current.layers
			current.free()
		if index == 0:
			patch.set_surface_override_material(0, _flat)
			continue
		# The walking shape stays on the original node when its mesh is hidden.
		var study := MeshInstance3D.new()
		study.name = "Study"
		study.mesh = patch.mesh
		study.layers = patch.layers
		patch.layers = 0
		patch.add_child(study)
		STUDIES[index].apply(study, row)
	styles.select(index)


func show_view(index: int) -> void:
	editor.navigation.frame_from(CAMERAS[index][0], CAMERAS[index][1])
	views.select(index)

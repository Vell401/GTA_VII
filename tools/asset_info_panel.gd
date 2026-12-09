extends PanelContainer

const Inspection := preload("res://tools/asset_inspection.gd")
@onready var levels: OptionButton = $Layout/Toolbar/Levels
@onready var _memory: Label = $Layout/Toolbar/Memory
@onready var _lod_caption: Label = $Layout/Toolbar/LOD
@onready var _figures: HFlowContainer = $Layout/Figures

var report: Inspection
var _model: Node3D
var _source := ""
var _expanded := true
var _values: Dictionary[String, Label] = {}
var _triangle_title: Label


func _ready() -> void:
	_add_metric("triangles", "Треугольники", "Число треугольников выбранного уровня с учётом экземпляров. В режиме «Авто» здесь указан LOD 0.")
	_add_metric("vertices", "Вершины", "Вершины в базовых буферах поверхностей с учётом экземпляров. Импортированные LOD используют тот же набор вершин.")
	_add_metric("resources", "Меши / материалы", "Количество уникальных ресурсов мешей и материалов модели.")
	_add_metric("source", "Файл на диске", "Размер файла-источника. Для сцены и скрипта внешние файлы считаются отдельно.")
	_add_metric("mesh_memory", "Буферы мешей", "Данные вершин, индексы всех LOD, теневые меши и буферы экземпляров. Общие ресурсы учитываются один раз.")
	_add_metric("textures", "Текстуры", "Оценка памяти текстур по формату, размерам и mip-уровням. Одна общая текстура учитывается один раз.")
	levels.item_selected.connect(_level_selected)
	resized.connect(_size_toolbar)
	_size_toolbar()
	levels.tooltip_text = "«Авто» выбирает детализацию по расстоянию. Ручной уровень фиксирует индексный буфер каждой поверхности. Для короткой цепочки используется её последний уровень."


func _size_toolbar() -> void:
	_lod_caption.text = "LOD" if size.x < 530.0 else "Детализация"


func _add_metric(key: String, caption: String, hint: String) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	column.tooltip_text = hint
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	_figures.add_child(column)
	var title := Label.new()
	title.text = caption
	title.add_theme_font_size_override("font_size", 13)
	title.modulate = Color("#b5c5ce")
	column.add_child(title)
	var number := Label.new()
	number.add_theme_font_size_override("font_size", 17)
	column.add_child(number)
	_values[key] = number
	if key == "triangles":
		_triangle_title = title


func set_model(model: Node3D, source: String) -> void:
	_model = model
	_source = source
	report = null
	levels.clear()
	_refresh()


func set_expanded(on: bool) -> void:
	_expanded = on
	_refresh()


func _refresh() -> void:
	visible = _expanded and is_instance_valid(_model)
	if not visible or report:
		return
	report = Inspection.new()
	report.inspect(_model, _source)
	var count := report.triangle_counts.size()
	if count == 1:
		levels.add_item("Только LOD 0")
		levels.set_item_metadata(0, -1)
	else:
		levels.add_item("Авто")
		levels.set_item_metadata(0, -1)
		for level in count:
			levels.add_item("LOD %d" % level)
			var i := levels.item_count - 1
			levels.set_item_metadata(i, level)
			levels.get_popup().set_item_tooltip(i, "%s треугольников" % _number(report.triangle_counts[level]))
	levels.select(0)
	levels.disabled = count == 1
	_values.vertices.text = _number(report.vertices)
	_values.resources.text = "%s / %s" % [_number(report.mesh_count), _number(report.material_count)]
	var suffix := _source.get_extension().to_upper()
	_values.source.text = (_bytes(report.source_bytes) + " · " + suffix) if report.source_bytes >= 0 else "—"
	_values.source.get_parent().tooltip_text = "%s\nРазмер файла-источника. Внешние зависимости сцены в это число не входят." % _source
	_values.mesh_memory.text = _bytes(report.mesh_bytes)
	var estimate := "≥ " if report.unknown_textures else "≈ "
	_memory.text = "Видеопамять  %s%s" % [estimate, _bytes(report.mesh_bytes + report.texture_bytes)]
	var tex := "≈ " + _bytes(report.texture_bytes) if report.texture_count else "0 Б"
	if report.unknown_textures:
		tex = "≥ " + _bytes(report.texture_bytes) if report.texture_bytes > 0 else "н/д"
	_values.textures.text = "%s · %d шт." % [tex, report.texture_count]
	_update_triangles(0)


func _level_selected(row: int) -> void:
	if not report:
		return
	var level: int = levels.get_item_metadata(row)
	report.show_level(level)
	_update_triangles(maxi(level, 0))


func _update_triangles(level: int) -> void:
	_triangle_title.text = "Треугольники · LOD %d" % level
	_values.triangles.text = _number(report.triangle_counts[level])


static func _number(value: int) -> String:
	var digits := str(value)
	var pos := digits.length() - 3
	while pos > 0:
		digits = digits.insert(pos, " ")
		pos -= 3
	return digits


static func _bytes(value: int) -> String:
	if value < 1024:
		return "%d Б" % value
	if value < 1048576:
		return ("%.1f КиБ" % (value / 1024.0)).replace(".", ",")
	if value < 1073741824:
		return ("%.2f МиБ" % (value / 1048576.0)).replace(".", ",")
	return ("%.2f ГиБ" % (value / 1073741824.0)).replace(".", ",")

extends RefCounted

const Terrain := preload("res://scripts/world/terrain.gd")
const Surfaces := preload("res://scripts/world/surface_materials.gd")
const CELL := 8.0
const RECORDS_PER_ROW := 256
const TONES := [Color("#acaa9d"), Color("#bdb6a6"), Color("#b18a72"), Color("#99a6aa"),
	Color("#b7aa91"), Color("#86969e")]

var parcels: ImageTexture
var buildings: ImageTexture


# The street outside a window is usually behind the camera. Store actual oriented
# building bounds once so its outline stays in the glass as the player turns.
func _init(lots: Array) -> void:
	var columns := ceili((Terrain.EAST - Terrain.WEST) / CELL)
	var rows := ceili((Terrain.SOUTH - Terrain.NORTH) / CELL)
	if lots.size() < 2:
		# The asset browser displays a single building with no neighbours.
		columns = 1
		rows = 1
	var occupancy := PackedByteArray()
	occupancy.resize(columns * rows * 2)
	var data := Image.create_empty(RECORDS_PER_ROW, ceili((lots.size() + 1.0) / RECORDS_PER_ROW) * 3,
		false, Image.FORMAT_RGBAF)
	for i in lots.size():
		var lot: Dictionary = lots[i]
		var kind: String = lot.get("kind", "house")
		if kind not in ["house", "midrise", "tower", "warehouse"]:
			continue
		var at: Vector3 = lot.get("position", Vector3.ZERO)
		var half := Vector2(lot.get("width", 10.0), lot.get("depth", 10.0)) * 0.475
		var angle: float = lot.get("rotation", 0.0)
		var cs := cos(angle)
		var sn := sin(angle)
		var extent := Vector2(absf(cs) * half.x + absf(sn) * half.y, absf(sn) * half.x + absf(cs) * half.y)
		var corner := Vector2(at.x - Terrain.WEST, at.z - Terrain.NORTH)
		var start := Vector2i(((corner - extent) / CELL).floor()).max(Vector2i.ZERO)
		var end := Vector2i(((corner + extent) / CELL).floor()).min(Vector2i(columns - 1, rows - 1))
		var id := i + 1
		for z in range(start.y, end.y + 1):
			for x in range(start.x, end.x + 1):
				var offset := (Vector2(x,z) + Vector2.ONE * 0.5) * CELL - corner
				var local := Vector2(cs * offset.x - sn * offset.y, sn * offset.x + cs * offset.y)
				if absf(local.x) <= half.x + CELL * 0.42 and absf(local.y) <= half.y + CELL * 0.42:
					var index := (z * columns + x) * 2
					occupancy[index] = id & 255
					occupancy[index + 1] = id >> 8
		var column := id % RECORDS_PER_ROW
		var row := floori(id / float(RECORDS_PER_ROW)) * 3
		var tone: Color = TONES[posmod(int(lot.get("variant", 0)), TONES.size())]
		if kind == "tower":
			tone = tone.lerp(Color("#536d7c"), 0.56)
		data.set_pixel(column, row, Color(at.x, at.y, at.z, angle))
		data.set_pixel(column, row + 1, Color(half.x, float(lot.get("height", 6.0)) * 0.94, half.y, 1.0))
		data.set_pixel(column, row + 2, tone.srgb_to_linear())
	parcels = ImageTexture.create_from_image(Image.create_from_data(columns, rows, false, Image.FORMAT_RG8, occupancy))
	buildings = ImageTexture.create_from_image(data)


func bind(material: ShaderMaterial) -> void:
	material.set_shader_parameter("reflected_parcels", parcels)
	material.set_shader_parameter("reflected_buildings", buildings)
	material.set_shader_parameter("reflection_grid", Vector3(Terrain.WEST, Terrain.NORTH, CELL))
	material.set_shader_parameter("reflection_sky", Surfaces.SKY)
	material.set_shader_parameter("reflection_sun", Surfaces.SUN)
	material.set_shader_parameter("reflection_yaw", Surfaces.SKY_OFFSET)
	material.set_shader_parameter("reflection_map_ready", true)

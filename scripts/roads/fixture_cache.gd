extends RefCounted

## Reuse the final lamp survey only when launching the full local island.
## Keep the road meshes, light nodes and physics bodies in their own scene.
const Parts := preload("res://scripts/roads/road_parts.gd")
const Drawn := preload("res://scripts/roads/drawn_road.gd")
const CACHE := "res://.godot/luma-bay-fixtures-v1.bin"
const MIN_PIECES := 512
const LIMIT := 8 * 1024 * 1024
const HEADER := 32
const FIELDS := 22
const KINDS := ["road", "path", "park", "viaduct", "rail_road", "tunnel"]
enum Type { MARINA, BOULEVARD, STRIP, SOFFIT, LENS }


static func enabled(count: int) -> bool:
	if count < MIN_PIECES or "--devtool-play-island" not in OS.get_cmdline_user_args():
		return false
	if Engine.is_editor_hint() or OS.has_feature("double") or OS.has_feature("web") or not Thread.is_main_thread():
		return false
	var project := ProjectSettings.globalize_path("res://project.godot")
	return project.is_absolute_path() and FileAccess.file_exists(project) \
			and FileAccess.file_exists("res://project.godot") and not FileAccess.file_exists("res://project.binary") \
			and DirAccess.dir_exists_absolute("res://.godot")


## Hash the actual imported scenes, including the bridge inside its wrapper.
## The source GLB alone cannot account for changes to the importer.
static func _scene(context: HashingContext, path: String) -> bool:
	if path.ends_with(".tscn"):
		var deps := ResourceLoader.get_dependencies(path)
		if deps.size() != 1:
			return false
		var nested := deps[0].get_slice("::", deps[0].count("::"))
		if not nested.ends_with(".glb") or not _scene(context, nested):
			return false
	elif path.ends_with(".glb"):
		var config := ConfigFile.new()
		if config.load(path + ".import") != OK:
			return false
		path = config.get_value("remap", "path", "")
		if not path.begins_with("res://.godot/imported/"):
			return false
	else:
		return false
	var digest := FileAccess.get_sha256(path)
	if digest.is_empty():
		return false
	context.update(digest.hex_decode())
	return true


func signature(pieces: Array, routes_for: Callable) -> PackedByteArray:
	var layout := routes_for.get_object() as GDScript
	if not layout or layout.resource_path != "res://scripts/roads/kit_layout.gd" \
			or routes_for.get_method() != &"routes_for" or routes_for.is_custom():
		return PackedByteArray()
	var roads := []
	var templates := {}
	for piece: Dictionary in pieces:
		var id: String = piece.id
		if id == "drawn":
			# Earlier path queries can use an approximate shell before the
			# live deck exists. Never mix that survey with the final one.
			var curve: RefCounted = piece.get("_curve")
			if not curve or not curve.has_meta(&"drawn_geometry"):
				return PackedByteArray()
			id = curve.template_id
		roads.append([piece.id, piece.pose, piece.get("curve")])
		templates[id] = true
	var lights: GDScript = layout.get_script_constant_map().RoadLights
	var deps := lights.get_script_constant_map()
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	# Include the loaded code. A release template can also run project.godot.
	var scripts := [get_script(), layout, lights, Drawn]
	for name: String in ["Parts", "Streets", "LightingSurvey", "RoadCurve", "Foundations", "Finish"]:
		scripts.append(deps.get(name))
	for script: GDScript in scripts:
		if not script or script.source_code.is_empty():
			return PackedByteArray()
		context.update(script.source_code.sha256_buffer())
	var boxes := {}
	for id: String in templates:
		var part: Dictionary = Parts.PARTS[id]
		if not _scene(context, part.path):
			return PackedByteArray()
		for item: Dictionary in part.get("fittings", []):
			if not boxes.has(item.id):
				boxes[item.id] = lights.call(&"_prop_box", item.id)
	var layout_bytes := var_to_bytes([Engine.get_version_info(), roads, boxes])
	if layout_bytes.is_empty():
		return PackedByteArray()
	context.update(layout_bytes)
	return context.finish()


## A row is made entirely of numbers. Do not deserialize Variants or
## resources from the cache. Storing scalars as doubles preserves tilts.
static func encode(lights: Array[Dictionary]) -> PackedByteArray:
	if lights.size() * FIELDS * 8 > LIMIT - HEADER:
		return PackedByteArray()
	var numbers := PackedFloat64Array()
	for light in lights:
		var kind := KINDS.find(light.kind)
		if kind < 0:
			return PackedByteArray()
		var base: Vector3 = light.base
		var axis: Basis = light.get("axes", Basis.IDENTITY)
		var direction: Vector3 = light.get("outward", light.get("beam"))
		var type := Type.BOULEVARD if light.get("boulevard", false) else Type.MARINA
		var width: float = light.get("width", 0.0)
		if light.kind == "tunnel":
			type = Type.LENS if light.has("beam") else (Type.SOFFIT if light.has("axes") else Type.STRIP)
			width = light.get("height", light.get("ceiling"))
		numbers.append_array(PackedFloat64Array([light.piece, kind, type, base.x, base.y, base.z,
				direction.x, direction.y, direction.z, axis.x.x, axis.x.y, axis.x.z, axis.y.x, axis.y.y,
				axis.y.z, axis.z.x, axis.z.y, axis.z.z, width, light.get("scale", 1.0),
				light.get("level", 0.0), light.get("tilt", 0.0)]))
	return numbers.to_byte_array()


static func decode(raw: PackedByteArray, count: int) -> Array[Dictionary]:
	if raw.size() % (FIELDS * 8) or raw.size() > LIMIT - HEADER:
		return []
	var data := raw.to_float64_array()
	var lights: Array[Dictionary] = []
	for i in range(0, data.size(), FIELDS):
		for j in FIELDS:
			if not is_finite(data[i+j]) or absf(data[i+j]) > 1e6:
				return []
		var piece := int(data[i])
		var kind := int(data[i+1])
		var type := int(data[i+2])
		if piece != data[i] or piece < 0 or piece >= count or kind != data[i+1] or kind < 0 \
				or kind >= KINDS.size() or type != data[i+2] or type < Type.MARINA or type > Type.LENS \
				or (KINDS[kind] == "tunnel") != (type >= Type.STRIP):
			return []
		var base := Vector3(data[i+3], data[i+4], data[i+5])
		var direction := Vector3(data[i+6], data[i+7], data[i+8])
		var axes := Basis(Vector3(data[i+9], data[i+10], data[i+11]), Vector3(data[i+12], data[i+13], data[i+14]),
				Vector3(data[i+15], data[i+16], data[i+17]))
		var width := data[i+18]
		if axes.determinant() < .01 or direction.is_zero_approx() or width <= 0.0 or width > 100.0:
			return []
		if type == Type.LENS:
			lights.append({"piece": piece, "base": base, "height": width, "beam": direction, "kind": "tunnel"})
		elif type == Type.STRIP or type == Type.SOFFIT:
			var strip := {"piece": piece, "kind": "tunnel", "base": base, "outward": direction, "ceiling": width}
			if type == Type.SOFFIT:
				strip.axes = axes
			lights.append(strip)
		else:
			if data[i+19] <= 0 or data[i+19] > 4:
				return []
			lights.append({"piece": piece, "kind": KINDS[kind], "base": base, "width": width,
					"outward": direction, "boulevard": type == Type.BOULEVARD, "scale": data[i+19],
					"axes": axes, "level": data[i+20], "tilt": data[i+21]})
	return lights


static func _checksum(inputs: PackedByteArray, data: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(inputs)
	context.update(data)
	return context.finish()


static func _restore(file: FileAccess, inputs: PackedByteArray, count: int) -> Array[Dictionary]:
	var length := file.get_length()
	if length <= HEADER or length > LIMIT:
		return []
	var header := file.get_buffer(HEADER)
	var data := file.get_buffer(length - HEADER)
	if data.size() != length - HEADER or _checksum(inputs, data) != header:
		return []
	return decode(data, count)


func resolve(pieces: Array, routes_for: Callable, survey: Callable, path := CACHE) -> Array[Dictionary]:
	var inputs := signature(pieces, routes_for)
	if inputs.is_empty():
		return survey.call(pieces, routes_for)
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			var cached := _restore(file, inputs, pieces.size())
			file.close()
			if not cached.is_empty():
				return cached
	var lights: Array[Dictionary] = survey.call(pieces, routes_for)
	var data := encode(lights)
	# Do not publish a lossy record if a future fixture needs extra fields.
	if data.is_empty() or decode(data, pieces.size()) != lights:
		return lights
	var temporary := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var output := FileAccess.open(temporary, FileAccess.WRITE)
	if output:
		output.store_buffer(_checksum(inputs, data))
		output.store_buffer(data)
		output.flush()
		var saved := output.get_error() == OK and output.get_position() == HEADER + data.size()
		output.close()
		if not saved or DirAccess.rename_absolute(temporary, path) != OK:
			DirAccess.remove_absolute(temporary)
	return lights

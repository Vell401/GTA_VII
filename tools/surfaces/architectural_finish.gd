@tool
extends RefCounted

## Shared scans replace the portable copies embedded by architecture/bake.py.
## Keep StandardMaterial3D, names and the source mesh for window lighting,
## district occlusion and the game's merged street and skyline LODs.
const DIR := "res://assets/surfaces/finishes/"
# Paint with roughness in alpha, OpenGL normal, tile size in metres, relief.
const FINISHES := {
	"concrete": [preload(DIR + "concrete.png"), preload("res://assets/surfaces/quay_concrete_normal.jpg"), 3.2, .60],
	"plaster": [preload(DIR + "stucco.png"), preload("res://assets/surfaces/plaster_normal.jpg"), 2.0, .66],
	"brick": [preload(DIR + "brick.png"), preload("res://assets/surfaces/town_brick_normal.jpg"), 2.0, .36],
	"wood": [preload(DIR + "timber.png"), preload("res://assets/surfaces/dock_wood_normal.jpg"), 1.8, 1.9],
	"felt": [preload(DIR + "felt.png"), preload("res://assets/surfaces/asphalt_normal.jpg"), 3.0, .48],
	"clay": [preload(DIR + "clay.png"), preload("res://assets/surfaces/plaster_normal.jpg"), 1.6, .35],
	"zinc": [preload(DIR + "zinc.png"), preload(DIR + "rolled_normal.png"), 2.8, .91],
	"enamel": [preload(DIR + "enamel.png"), preload(DIR + "rolled_normal.png"), 1.2, .32],
}
const EXCLUDE := [
	"glass", "window", "sash", "glazing", "curtain wall", "sign ", "stencil", "print", "lens",
	"equipment", "machin", "instrument", "appliance", "compressor", "turbine", "impeller",
	"conveyor", "safety", "wire rope", "cabinet", "fixings", "contact metal", "joinery shadow",
	"generator", "tool ", "alondra courier", "alba ", "fleet", "car enamel", "handler",
	"carriage", "chassis", "gasket", "seal", "rubber", "fastener", "fitting", "hardware",
]
# Opaque vision panels between the tower mullions. The shop, balcony and
# lobby materials use transmission or alpha and retain their original tint.
const TOWER_GLASS := [
	"curtain wall", "vision glass", "office glass", "office sash", "pacific blue glass",
	"pacific smoked glass", "weather glass sea green", "weather glass sky silver",
]
# Only names used on solid construction materials qualify. Match whole
# finishes before their constituent parts (porcelain enamel, zinc steel).
const TYPES := {
	"felt": ["bitumen", "membrane", "mineral cap", "roofing felt"],
	"zinc": ["galvan", "zinc", "oxide red siding", "folded siding", "seamed roofing", "corrugated",
		"standing seam", "sheet", "roofing", "weathering steel", "weathered blue steel", "oxide on steel",
		"patina", "verdigris", "copper", "oxidis", "oxidiz", "stage cladding", "hangar door", "roof liner",
		"chalked silo", "mixer wall", "mill scale", "fence steel", "aged cast bronze", "turquoise panel"],
	"enamel": ["enamel", "steel", "cast iron", "ironwork", "structural", "folded plate", "alloy", "nickel",
		"brass", "bronze", "alumi", "metal", "powder coat", "flashing", "upper works", "shade blades",
		"vitreous", "deep iron", "graphite iron", "stainless", "shutter paint", "trestle iron",
		"gallery iron", "door skin", "service doors", "sectional doors"],
	"clay": ["tile", "terracotta", "terra cotta", "ceramic", "cotto ", "porcelain", "glaze", "clay",
		"faience", "arch brick", "paver", "breeze block", "roof pan", "fired arch", "kiln clinker"],
	"concrete": ["limestone", "soffit", "balcony edge", "marble", "sandstone", "paving joints", "paving mortar",
		"recessed warm joints", "mineral grey", "coping", "terrazzo", "antique dado", "bullnose",
		"traffic topping", "slate"],
	"plaster": ["plaster", "old almond paint", "old spruce paint"],
	"wood": ["millwork", "mahogany", "joinery", "roof shake", "oriel panel", "redwood moulding"],
}


static func document(path: String) -> Dictionary:
	# Godot strips image names from embedded PortableCompressedTexture2D.
	# Read just the GLB JSON chunk, leaving binary geometry and maps alone.
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	file.get_32()
	return JSON.parse_string(file.get_buffer(length).get_string_from_utf8())


static func scans(data: Dictionary) -> Dictionary:
	var result := {}
	for mat: Dictionary in data.get("materials", []):
		var pbr: Dictionary = mat.get("pbrMetallicRoughness", {})
		if not pbr.has("baseColorTexture") or not mat.has("normalTexture"):
			continue
		var texture: Dictionary = data.textures[int(pbr.baseColorTexture.index)]
		var image: Dictionary = data.images[int(texture.source)]
		if image.get("name", "") in ["concrete", "wood", "plaster", "brick"]:
			result[mat.name] = image.name
	return result


static func _matches(label: String, terms: Array) -> bool:
	for term: String in terms:
		if label.contains(term):
			return true
	return false


static func _finish(label: String) -> String:
	if not _matches(label, EXCLUDE):
		for kind: String in TYPES:
			if _matches(label, TYPES[kind]):
				return kind
	return ""


static func apply(material: Material, authored: Dictionary, structural: bool) -> void:
	var mat := material as StandardMaterial3D
	if not mat or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.emission_enabled \
			or mat.vertex_color_use_as_albedo or mat.roughness_texture:
		return
	if structural and not mat.albedo_texture and mat.roughness < .30 and mat.metallic >= .32 \
			and _matches(mat.resource_name.to_lower(), TOWER_GLASS):
		# Preserve the silver/blue differences between panes and the real
		# sky reflection. Already dark cobalt and neutral blinds change least.
		var glass := mat.albedo_color
		var coating := smoothstep(.16, .33, glass.r) * smoothstep(.02, .13, glass.b - glass.r)
		mat.albedo_color = glass * Color.WHITE.lerp(Color(.67, .92, .99), coating)
		return
	var kind: String = authored.get(mat.resource_name, "")
	if kind.is_empty():
		if not structural or mat.albedo_texture or mat.normal_enabled or mat.roughness < .30:
			return
		kind = _finish(mat.resource_name.to_lower())
		if kind.is_empty():
			return
		# Local metre coordinates follow rotated placements, including curved
		# hangar roofs. Keep the original vertices, tangents and index LODs.
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE / float(FINISHES[kind][2])
		# Compensate for the neutral tile mean, also used in building_lod.gd.
		var paint := mat.albedo_color
		mat.albedo_color = Color(paint / maxf(.89, paint.v), 1.0)
	var maps: Array = FINISHES[kind]
	mat.albedo_texture = maps[0]
	mat.roughness_texture = maps[0]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
	mat.normal_enabled = true
	mat.normal_texture = maps[1]
	mat.normal_scale = maps[3]

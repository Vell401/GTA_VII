@tool
extends RefCounted

## Each alternative is an sRGB paint chip for the first named finish.
## Retain the relative tones of adjoining boards, brick courses and repairs.
## The source materials, normal maps, lettering and shop interiors stay shared.
const SHADER := preload("res://scripts/game/session/facade_lod.gdshader")
const NAMES := {"clay": "Глина", "tide": "Прибой", "sage": "Шалфей", "sand": "Песок"}
const WALLS := {
	"alianza_exchange": [["Alianza rust brick", "Alianza dark pressed brick"],
			["a14936", "6b747e", "86745c", "c78956"]],
	"aliso_court": [["Aliso limewash"],
			["eab399", "a2c1c5", "b2c9b0", "f7edd2"]],
	"azahar_dingbat": [["Azahar custard stucco"],
			["eba788", "90b9be", "a7bd9c", "e9c380"]],
	"bayglass_florist": [["Buttercream weatherboards"],
			["e9ad99", "92bbc0", "a4c9a1", "f3cc83"]],
	"bayshore_flats": [["Bayshore olive weatherboards", "Chalked sage lap siding"],
			["bb786b", "6692a2", "70a591", "c19769"]],
	"breakwater_lofts": [["Salt red warehouse brick", "Russet arch brick", "Overfired arch brick", "Repaired oxblood brick"],
			["9c543d", "7a7376", "867464", "bf895f"]],
	"cabrillo_workhall": [["Cabrillo pearl plaster"],
			["eac3ab", "a9c8d4", "b9d1c4", "f1d89b"]],
	"canal_gardens": [["Canal pale precast panels"],
			["e0ad96", "a8c3d1", "c0ccad", "e4c698"]],
	"citrus_market": [["Butter stucco"],
			["d4845b", "7da4a5", "8eb091", "dfa64f"]],
	"cobre_design_house": [["Cobre buff sandstone"],
			["c77d5f", "8daeb9", "aeb59e", "d6b17e"]],
	"driftwood_cottage": [["Sea-glass clapboard 1", "Sea-glass clapboard 2", "Sea-glass clapboard 3"],
			["d17c67", "6995af", "97ab68", "e5b674"]],
	"foxtail_house": [["Foxtail oyster stucco"],
			["e8b19a", "a8c4cc", "c1d0b1", "f5d8a3"]],
	"hillcourt_apts": [["Dusty orchid mineral paint"],
			["cb8576", "6a9cb2", "91a377", "c7a267"]],
	"juniper_victorian": [["Sage clapboard", "Bevelled siding edges"],
			["ba7771", "668ea1", "689a93", "c99766"]],
	"laurel_duplex": [["Laurel golden ochre render"],
			["cb8368", "88a5b1", "9ba88a", "e2bc84"]],
	"loma_block_house": [["Oxide rose stucco", "Sun scoured stucco"],
			["bf6e4c", "83a4ab", "93a584", "d49f58"]],
	"mariposa_walkup": [["Mariposa red common brick", "Brown clinker brick"],
			["ac563d", "787a81", "95846c", "c08b61"]],
	"marlin_dispatch": [["Shell dispatch plaster"],
			["da9b7a", "b3c9d1", "aebfa3", "f4cc83"]],
	"mesa_starter": [["Mesa seafoam render"],
			["d28169", "85aabd", "98b382", "d8b270"]],
	"morada_adobe": [["Morada straw lime"],
			["c97853", "99aaac", "a6a887", "edc48a"]],
	"nopal_corner": [["Nopal sunburnt salmon", "Red oxide base coat", "Faded limewash"],
			["cd775e", "7ca6b1", "8fb5a4", "e3b66b"]],
	"paper_nautilus": [["Sea-green cast iron", "Bottle-green iron shadows"],
			["914f4a", "355678", "47634c", "937044"]],
	"poppy_surf": [["Poppy washed sea green"],
			["c96c53", "678da5", "67978b", "f1b765"]],
	"redwood_corner": [["Russet bakehouse brick"],
			["994e38", "7c818a", "997d69", "c7976a"]],
	"rivet_toolroom": [["Rivet red kiln brick"],
			["a14a36", "68787e", "88765f", "ca8a50"]],
	"seacliff_walkup": [["Seacliff ink blue weatherboards"],
			["a76655", "507586", "708f7b", "b28e60"]],
	"side_b_records": [["Fired copper brick", "Dark pressed arch brick"],
			["aa4e37", "696778", "886b59", "cd8e58"]],
	"sienna_tailor": [["Sienna lime stucco"],
			["c57f6d", "86a1ac", "9fb694", "e8ca90"]],
	"solano_bungalow": [["Sage lap siding 0", "Sage lap siding 1", "Sage lap siding 2"],
			["c97861", "61809a", "64a08b", "d3a15c"]],
	"taller_training_hall": [["Taller oyster aggregate"],
			["df9d7d", "a1bcc2", "adbea5", "e5c082"]],
}

var _paints := {}


static func accepts(id: String, coat: Variant) -> bool:
	return coat is String and WALLS.has(id) and NAMES.has(coat)


static func slots(source: ArrayMesh) -> PackedInt32Array:
	var id := source.resource_path.get_slice("::", 0).get_file().get_basename()
	var indices := PackedInt32Array()
	if not WALLS.has(id):
		return indices
	# Keep the reference finish first, independent of the importer's order.
	for label: String in WALLS[id][0]:
		var start := indices.size()
		for i in source.get_surface_count():
			var mat := source.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name == label and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				indices.append(i)
		if indices.size() == start:
			return PackedInt32Array()
	return indices


func apply(building: Node3D, id: String, coat: String) -> bool:
	if not accepts(id, coat):
		return false
	var visual := building.find_child("*", true, false) as MeshInstance3D
	if not visual or not visual.mesh is ArrayMesh or visual.material_override or visual.material_overlay:
		return false
	var key := id + "/" + coat
	if not _paints.has(key):
		var source := visual.mesh as ArrayMesh
		var indices := slots(source)
		if indices.is_empty():
			return false
		var reference := source.surface_get_material(indices[0]) as StandardMaterial3D
		var desired := Color(WALLS[id][1][NAMES.keys().find(coat)])
		var tint := desired / reference.albedo_color
		var finishes := {}
		for index in indices:
			var paint := source.surface_get_material(index).duplicate() as StandardMaterial3D
			paint.albedo_color = (paint.albedo_color * tint).clamp()
			finishes[index] = paint
		var batch := ShaderMaterial.new()
		batch.shader = SHADER
		batch.set_shader_parameter("wall_tint", Vector3(tint.r, tint.g, tint.b))
		_paints[key] = {"surfaces": finishes, "batch": batch}
	var palette: Dictionary = _paints[key]
	for i: int in palette.surfaces:
		if visual.get_surface_override_material(i) and visual.get_surface_override_material(i) != palette.surfaces[i]:
			return false
	for i: int in palette.surfaces:
		visual.set_surface_override_material(i, palette.surfaces[i])
	visual.set_meta(&"_facade_paint", palette)
	return true

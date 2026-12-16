@tool
extends RefCounted

## Bound the simplification error in model units without re-importing vertices.
## Wheels and aircraft rotors often share one mesh across several instances.
static func limit_error(mesh: ArrayMesh, limit: float, checked: Dictionary) -> void:
	if not mesh or checked.has(mesh):
		return
	checked[mesh] = true
	var shadow := mesh.shadow_mesh
	# Each pair contains the error and the corresponding packed index buffer.
	var surfaces: Array = mesh.get("_surfaces")
	var changed := false
	for surface: Dictionary in surfaces:
		var levels: Array = surface.get("lods", [])
		for i in range(0, levels.size(), 2):
			if float(levels[i]) > limit:
				surface["lods"] = levels.slice(0, i)
				changed = true
				break
	if changed:
		mesh.clear_surfaces()
		mesh.set("_surfaces", surfaces)
		mesh.shadow_mesh = shadow
	limit_error(shadow, limit, checked)

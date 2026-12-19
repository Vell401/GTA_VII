@tool
extends RefCounted

## Aircraft and yachts use named glTF materials instead of the road fleet's
## palette. Keep each shared material on its original surfaces and mesh LODs.
static func apply(scene: Node) -> void:
	var parts := scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		parts.append(scene)
	var seen := {}
	for item: MeshInstance3D in parts:
		var mesh := item.mesh
		if not mesh:
			continue
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as StandardMaterial3D
			if material and not seen.has(material):
				seen[material] = true
				_finish(material)


static func _finish(material: StandardMaterial3D) -> void:
	# Lettering and gauge faces have their own textures and alpha masks.
	if material.albedo_texture or material.emission_enabled:
		return
	var label := material.resource_name.to_lower()
	if material.albedo_color.a < 1.0:
		# Carrier.set_first_person recognises only alpha-blended cabin panes.
		# No pane is opaque enough to contribute to the glTF depth prepass.
		if label in ["solar cover glass", "pressed clear table glass"]:
			return
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.metallic_specular = .78
		material.roughness = clampf(material.roughness, .105, .135)
		return
	if "rubber" in label or "tyre" in label or "seals" in label or "epdm" in label:
		material.metallic_specular = .30
		return
	if "polished" in label or "plated" in label or "buffed" in label:
		material.metallic = maxf(material.metallic, .92)
		material.roughness = clampf(material.roughness, .16, .21)
		return
	# Keep instrument enamel, antifouling, bare alloys and non-slip decks matte.
	if material.roughness > .45 or "instrument" in label:
		return
	if "enamel" in label or "lacquer" in label or "gelcoat" in label \
			or "polyurethane" in label or "boot top" in label \
			or label in ["pearl ivory grp", "sea salt awlgrip", "warm pearl composite",
				"chalk pearl mouldings", "warm porcelain mouldings"]:
		material.clearcoat_enabled = true
		material.clearcoat = .78
		material.clearcoat_roughness = clampf(.62 * material.roughness, .15, .26)

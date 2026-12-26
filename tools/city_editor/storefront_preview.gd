extends RefCounted

## Local lens and beam aimed at the shelves or front display of each storefront.
const FIXTURES := {
	"citrus_market": [
		[Vector3(-4.12, 3.08, -3.81), Vector3(0, -1, .48), "#ffe0aa", .38, 6.9],
		[Vector3(2.20, 3.08, -3.81), Vector3(0, -1, .51), "#ffe0aa", .38, 7.3],
		[Vector3(-.72, 2.92, -6.03), Vector3(0, -1, .18), "#ffd291", .42, 6.1],
	],
	"alameda_mercado": [
		[Vector3(0, 3.41, -5.40), Vector3(0, -1, -.38), "#ffce87", .55, 7.8],
		[Vector3(-3.68, 2.59, -6.32), Vector3(.06, -1, .19), "#ffd788", .37, 5.75],
		[Vector3(3.68, 2.59, -6.32), Vector3(-.06, -1, .21), "#ffe1b6", .34, 5.75],
	],
	"lirio_atelier": [
		[Vector3(-3.16, 3.16, -5.23), Vector3(.18, -1, -.23), "#ffd79b", .44, 7.3],
		[Vector3(3.16, 3.16, -5.23), Vector3(-.25, -1, -.18), "#ffdda9", .44, 7.3],
	],
	"rosal_courtyard": [
		[Vector3(-6.04, 2.66, -4.02), Vector3(.06, -1, -.21), "#ffe4aa", .37, 5.3],
		[Vector3(5.76, 2.61, -3.72), Vector3(-.06, -1, -.26), "#ffe4aa", .37, 5.3],
		[Vector3(.52, 2.98, -.35), Vector3(0, -1, -.15), "#ffe4aa", .37, 4.7],
		[Vector3(.52, 3.17, -6.11), Vector3(0, -1, -.22), "#ffe4aa", .37, 4.0],
	],
	"redwood_corner": [
		[Vector3(.35, 3.18, -2.35), Vector3(.35, -1, -.28), "#ffd3a0", .34, 7.0],
	],
	"paper_nautilus": [
		[Vector3(.22, 3.32, -4.25), Vector3(.20, -1, .26), "#ffddb7", .34, 7.6],
	],
	"bayglass_florist": [
		[Vector3(-1.85, 2.94, -3.8), Vector3(.25, -1, -.26), "#ffded0", .40, 6.7],
	],
	"side_b_records": [
		[Vector3(.10, 3.18, -4.05), Vector3(-.16, -1, .28), "#d8e6ff", .34, 6.8],
	],
}


static func fixtures(objects: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in objects:
		if not FIXTURES.has(row.id):
			continue
		var pose: Transform3D = row.pose
		var scale_factor := float(row.get("scale", 1.0))
		var forward := -pose.basis.z
		for spec: Array in FIXTURES[row.id]:
			var lens: Vector3 = spec[0]
			var beam: Vector3 = spec[1]
			result.append({"at": pose * (lens * scale_factor), "outward": forward,
				"beam": (pose.basis * beam).normalized(), "tint": Color(spec[2]),
				"width": float(spec[3]) * scale_factor, "range": float(spec[4]) * scale_factor, "stock": true})
	return result

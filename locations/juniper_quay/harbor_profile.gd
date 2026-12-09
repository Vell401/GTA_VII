extends RefCounted

## Metres relative to the main harbour's waterline. The surveyed quay lies
## between points 2 and 3. Either end opens into a natural embankment.
const SHORE := [
	Vector2(-561, -208), Vector2(-380, -178), Vector2(-274, -152),
	Vector2(334, -152), Vector2(414, -142), Vector2(486, -110),
	Vector2(552, -75), Vector2(590, 44), Vector2(575, 177),
	Vector2(511, 233), Vector2(369, 209), Vector2(248, 183),
	Vector2(90, 177), Vector2(-80, 177), Vector2(-259, 204),
	Vector2(-423, 226), Vector2(-570, 213), Vector2(-592, 92),
	Vector2(-586, -75),
]
const BOUNDS := AABB(Vector3(-592, -3.2, -208), Vector3(1182, 4.3, 441))
const BANK_TOP := 1.015
const BED_LEVEL := -3.2


static func ring() -> PackedVector2Array:
	return PackedVector2Array(SHORE)


static func cuts(pose: Transform3D) -> Array:
	var boundary := ring()
	var triangles := Geometry2D.triangulate_polygon(boundary)
	var result := []
	for i in range(0, triangles.size(), 3):
		var cut := PackedVector2Array()
		for j in 3:
			var planar := boundary[triangles[i + j]]
			var point := pose * Vector3(planar.x, 0, planar.y)
			cut.append(Vector2(point.x, point.z))
		result.append(cut)
	return result

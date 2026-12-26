extends RefCounted

## Local points on the customer side of each threshold or service window.
## Bevelled entries face along their own normal, independently of street yaw.
const CORNER := Vector3(1, 0, -1)
const DOORS := {
	# Interior counters also specify the floor or deck at the map marker.
	"alameda_mercado": ["Mercado Alameda", Vector3(-2.08, 1.25, -2.54), Vector3.RIGHT, .054],
	"arena_surf_club": ["Прокат Arena Surf Club", Vector3(.17, 1.21, -1.45), Vector3.FORWARD, .088],
	"lirio_atelier": ["Галерея керамики Lirio", Vector3(.87, 1.19, 5.32), Vector3.FORWARD, .09],
	"rivet_toolroom": ["Спецодежда Rivet", Vector3(-.2, 1.24, 1.42), Vector3.FORWARD, .04],
	"rosal_courtyard": ["Пекарня Rosal", Vector3(-5.65, 1.38, -6.31)],
	"citrus_market": ["Citrus Corner", Vector3(5.73, 1.38, -3.48), CORNER],
	"side_b_records": ["Side B Records", Vector3(3.59, 1.38, -4.64), CORNER],
	"redwood_corner": ["Redwood Corner", Vector3(4.85, 1.38, -3.33), CORNER],
	"manta_diner": ["Manta Diner", Vector3(2.04, 1.38, -4.45), Vector3(.77, 0, -2.23)],
	"paper_nautilus": ["Paper Nautilus", Vector3(-.04, 1.38, -8.32)],
	"bayglass_florist": ["Bayglass Florist", Vector3(1.65, 1.38, -4.55)],
	"seafoam_cycles": ["Seafoam Cycles", Vector3(-.75, 1.38, -3.75)],
	"poppy_surf": ["Poppy Surf", Vector3(.10, 1.38, -3.05)],
	"sienna_tailor": ["Ателье Sienna", Vector3(-2.70, 1.38, -5.28)],
	"sunset_laundrette": ["Sunset Spin", Vector3(2.20, 1.38, -4.10)],
	"tidal_fishmarket": ["Рыбный рынок Bluefin", Vector3(4.47, 1.12, -4.50)],
	"dawn_petrol": ["Dawn Service", Vector3(-7.12, 1.38, 5.18), Vector3(.122, 0, -.993)],
	"solstice_cinema": ["Касса Solstice", Vector3(-.49, 1.42, -13.27)],
	"huerta_fruit_stall": ["Фрукты Huerta", Vector3(.06, 1.09, -1.12)],
	"sol_gelato": ["Мороженое Sol", Vector3(-.09, 1.18, -.56)],
	"paloma_coffee_cart": ["Кофейня Paloma", Vector3(0, 1.10, -.69)],
	"nautilus_book_cart": ["Книжная тележка Nautilus", Vector3(0, 1.00, -.35)],
	"bayglass_flower_stand": ["Цветы Bayglass", Vector3(0, 1.04, -.52)],
}


static func shop(item: Dictionary) -> Dictionary:
	var spec: Array = DOORS[item.id]
	var pose: Transform3D = item.pose
	var point: Vector3 = pose * spec[1]
	var normal: Vector3 = spec[2] if spec.size() > 2 else Vector3.FORWARD
	var front := (pose.basis * normal).normalized()
	# Side B has a cast iron post directly on the bisector of the corner.
	var toward_street := -pose.basis.z.normalized() if item.id == "side_b_records" else front
	var approach := Vector3(point.x, pose.origin.y, point.z) + toward_street * 1.6
	if spec.size() > 3:
		approach += pose.basis.y * float(spec[3])
	return {"id": "shop." + item.key, "kind": "Магазин", "title": spec[0], "hint": "Смотреть товары",
			"model": item.id, "point": point, "front": front, "approach": approach, "owner": item.owner}

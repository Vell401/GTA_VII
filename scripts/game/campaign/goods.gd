extends RefCounted

## A receipt identifies the vendor and a specific offer. Keep these IDs and
## prices readable for old campaigns when introducing a new range or tariff.
const STOCK := {
	"alameda_mercado": ["sample", "fruit", "juice", "guide"],
	"arena_surf_club": ["binoculars", "water"],
	"lirio_atelier": ["mug", "guide"],
	"rivet_toolroom": ["wardrobe", "guide"],
	"rosal_courtyard": ["sample", "roll", "coffee", "croissant"],
	"citrus_market": ["sample", "juice", "fruit"],
	"side_b_records": ["single", "guide"],
	"redwood_corner": ["sample", "croissant", "roll"],
	"manta_diner": ["sample", "coffee", "cherry_pie", "shake", "mug"],
	"paper_nautilus": ["guide", "single"],
	"bayglass_florist": ["bouquet"],
	"seafoam_cycles": ["water", "energy_bar", "guide"],
	"poppy_surf": ["binoculars", "water"],
	"sienna_tailor": ["wardrobe"],
	"sunset_laundrette": ["wardrobe", "coffee"],
	"tidal_fishmarket": ["fish_roll", "lemonade"],
	"dawn_petrol": ["water", "coffee", "guide"],
	"solstice_cinema": ["popcorn", "lemonade"],
	"huerta_fruit_stall": ["apple", "strawberry", "orange", "mango", "pineapple", "lemon"],
	"sol_gelato": ["gelato", "gelato_double"],
	"paloma_coffee_cart": ["sample", "coffee", "croissant"],
	"nautilus_book_cart": ["guide"],
	"bayglass_flower_stand": ["bouquet"],
}

const MUG_TEA_SECONDS := 30

# Seconds are spent only while on foot. Each snack is eaten on the spot.
const PRODUCTS := {
	"sample": {"title": "Бесплатная проба", "price": 0, "seconds": 15},
	# Left to right on the two tiers of Huerta, then the two cone sizes at Sol.
	"apple": {"title": "Яблоко", "price": 3, "seconds": 40},
	"strawberry": {"title": "Клубника", "price": 4, "seconds": 55},
	"orange": {"title": "Апельсин", "price": 2, "seconds": 30},
	"mango": {"title": "Манго", "price": 3, "seconds": 40},
	"pineapple": {"title": "Ананас", "price": 5, "seconds": 70},
	"lemon": {"title": "Лимон", "price": 2, "seconds": 30},
	"gelato": {"title": "Рожок с одним шариком", "price": 3, "seconds": 40},
	"gelato_double": {"title": "Рожок с двумя шариками", "price": 5, "seconds": 70},
	"juice": {"title": "Апельсиновый фреш", "price": 3, "seconds": 40},
	"fruit": {"title": "Фруктовый салат", "price": 6, "seconds": 80},
	"croissant": {"title": "Миндальный круассан", "price": 4, "seconds": 55},
	"roll": {"title": "Булочка с корицей", "price": 3, "seconds": 40},
	"coffee": {"title": "Эспрессо", "price": 3, "seconds": 45},
	"cherry_pie": {"title": "Вишнёвый пирог", "price": 5, "seconds": 70},
	"shake": {"title": "Молочный коктейль", "price": 4, "seconds": 55},
	"water": {"title": "Вода с лаймом", "price": 2, "seconds": 30},
	"energy_bar": {"title": "Ореховый батончик", "price": 4, "seconds": 60},
	"fish_roll": {"title": "Ролл с лососем", "price": 7, "seconds": 90},
	"lemonade": {"title": "Домашний лимонад", "price": 3, "seconds": 40},
	"popcorn": {"title": "Карамельный попкорн", "price": 4, "seconds": 55},
	"single": {"title": "Пластинка Side B", "price": 14, "detail": "Слушать концертную запись из рюкзака"},
	"guide": {"title": "Путеводитель по лавкам", "price": 8, "detail": "Искать по названию и ставить метки"},
	"wardrobe": {"title": "Чехол для одежды", "price": 12, "detail": "Сохранять любимый комплект одежды"},
	"binoculars": {"title": "Морской бинокль", "price": 18, "detail": "Рассматривать город издалека"},
	"bouquet": {"title": "Букет Bayglass", "price": 9, "detail": "Можно подарить прохожему"},
	"mug": {"title": "Кружка Lirio", "price": 10, "detail": "Чай в автодоме бодрит дольше"},
}


static func sold_by(shop: String, product: String) -> bool:
	return STOCK.has(shop) and product in STOCK[shop]


static func carry(product: String) -> bool:
	return not PRODUCTS[product].has("seconds")


static func empty_bag() -> Dictionary:
	return {"owned": {}, "samples": {}, "outfit": -1, "style": {}}


## A fitting room may supply a snapshot of model IDs and colour swatches
## in addition to the three quick-change slots. The profile file is separate.
static func _style(event: Dictionary, bag: Dictionary) -> bool:
	var raw: Variant = event.get("style", {})
	if not raw is Dictionary or raw.size() > 32:
		return false
	var snapshot := {}
	for field in raw:
		var number: Variant = raw[field]
		if not field is String or field.is_empty() or field.length() > 32:
			return false
		if not (number is int or number is float) or not is_finite(number) or number < 0 \
				or number > 255 or floorf(number) != number:
			return false
		snapshot[field] = int(number)
	if event.has("style"):
		if not snapshot.has("look"):
			return false
		event.style = snapshot
	bag.style = snapshot
	return true


## Reconstruct a member's belongings from validated operations, including
## zero-dollar samples, outfit choices and handovers. Do not apply a second
## gift, or let an absent wardrobe restore an outfit.
static func apply(event: Dictionary, bag: Dictionary) -> bool:
	match event.kind:
		"purchase":
			if not event.get("shop") is String or not event.get("product") is String:
				return false
			if not sold_by(event.shop, event.product) or event.amount != PRODUCTS[event.product].price:
				return false
			if event.product == "sample":
				if bag.samples.has(event.shop):
					return false
				bag.samples[event.shop] = true
			elif carry(event.product):
				if bag.owned.has(event.product):
					return false
				bag.owned[event.product] = true
			return true
		"gift":
			return event.amount == 0 and bag.owned.erase("bouquet")
		"outfit":
			var choice: Variant = event.get("outfit")
			if event.amount != 0 or not bag.owned.has("wardrobe") or not (choice is float or choice is int):
				return false
			if not is_finite(choice) or choice < 0 or choice > 2 or floorf(choice) != choice:
				return false
			event.outfit = int(choice)
			bag.outfit = event.outfit
			return _style(event, bag)
	return false

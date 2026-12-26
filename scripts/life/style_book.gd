extends RefCounted

## A saved look contains stable model IDs and swatch indices only. Zero means
## the artist's original colour. No resources or executable data in the save.
const Cast := preload("res://scripts/life/walker_batches.gd")
const Look := Cast.Look
const FILE := "user://boardwalk-outfits.json"
const SLOTS := 4
const DEFAULT := {"look": Look.BAY, "haircut": Cast.PLAYER_HAIR, "shape": 0, "detail": 0, "build": 1,
	"skin": 0, "hair": 0, "eyes": 0, "jacket": 0, "trousers": 0, "shoes": 0, "trim": 0}
const ORDER := [Look.BAY, Look.SHORE, Look.GARAGE, Look.LEA, Look.NIKO, Look.CREW, Look.COURIER, Look.MARKET,
	Look.BARISTA, Look.SKATER, Look.MARINER, Look.RUNNER, Look.PHOTOGRAPHER, Look.VISITOR,
	Look.CLUB, Look.BRETON, Look.VARSITY]
const TITLES := ["Яхт-клуб", "Бретонка", "Колледж", "Докер", "Курьер", "Покупательница",
		"Лея", "Нико", "BAY 27", "Пальмы", "Механик", "Бариста", "Скейтер", "Рыбак", "Бегунья", "Фотограф", "Турист"]
const HAIR_NAMES := ["Короткий пробор", "Каре", "Волна", "Хвост", "Каска", "Фейд", "Мягкие волны", "Пучок", "Кудри",
	"Боковой пробор", "Косынка", "Бини", "Кепка", "Козырёк", "Каре с чёлкой", "Панама"]
const SHAPES := ["Исходное", "Широкое", "Узкое", "Округлое", "Вытянутое", "Высокие скулы"]
const DETAILS := ["Естественная", "Веснушки", "Щетина", "Румянец"]
const FIT := ["Стройное", "Обычное", "Крепкое", "Плотное"]
const WIDTH := [.92, 1., 1.073, 1.14]
const LABELS := {"look":"Образ", "haircut":"Причёска", "shape":"Лицо", "detail":"Кожа", "build":"Телосложение",
	"skin":"Тон кожи", "hair":"Волосы", "eyes":"Глаза", "jacket":"Верх", "trousers":"Низ", "shoes":"Обувь", "trim":"Детали"}
const FABRIC := ["", "f7edd1","c38e50","b74a33","7a2c39","53694b","276766","416b87","253451","4a414f","29252a"]
const PALETTES := {
	"skin": ["", "f1c8b0","e4ae87","d89974","c5835c","b27455","9b6043","834833","693e2b","512f23","41251e"],
	"hair": ["", "1f1b1b","322523","53332a","774126","aa5731","926345","c6975f","d4bc8d","827777","d3c8b6"],
	"eyes": ["", "422c21","623826","825334","977348","617447","4b7869","467087","637e99","959d9e","464546"],
	"jacket": FABRIC, "trousers": FABRIC, "shoes": FABRIC, "trim": FABRIC
}
const FIELDS := [
	["shape","detail","build","skin","eyes"],
	["haircut","hair"],
	["jacket","trousers","trim","shoes"],
]
const HERO_CUTS := [Look.BAY, Look.SHORE, Look.GARAGE]
const SYMBOLS := "0123456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const CODE_FIELDS := ["look","haircut","shape","detail","build","skin","hair","eyes","jacket","trousers","trim","shoes"]

# These are regular editable profiles, with the same codes used by the
# clipboard and the portable exporter. No extra meshes or per-frame work.
const RESIDENTS := [
	["Инес","ines","LB1-6E53-2567-98A1"],
	["Марко","marco","LB1-7202-3644-2849"],
	["Роза","rosa","LB1-B333-1772-418A"],
	["Джоэл","joel","LB1-CB21-1355-6511"],
	["Ава","ava","LB1-F730-0278-781A"],
	["Сэм","sam","LB1-D910-3398-6299"],
	["Джун","june","LB1-1A51-1516-6891"],
	["Реми","remy","LB1-8620-1833-612A"],
	["Сильвия","silvia","LB1-5933-24A4-68A9"],
	["Чейз","chase","LB1-A512-3713-8A21"],
	["Нора","nora","LB1-E831-2536-461A"],
	["Гектор","hector","LB1-G052-35A4-6127"],
	["Райан","ryan","LB1-9D41-1253-1872"],
	["Вера","vera","LB1-3443-0885-5849"],
	["Луис","luis","LB1-4B12-2617-3171"],
	["Скай","sky","LB1-8753-0426-A847"],
	["Тео","teo","LB1-2C40-1554-3519"],
	["Элли","ellie","LB1-0F31-1398-628A"],
]

var slots: Array[Dictionary] = []
var active := 0
var path := FILE


func _init() -> void:
	for i in SLOTS:
		slots.append({})


static func hair_choices(model: int) -> Array:
	# Hats and headscarves are built together with their lining. Only
	# complete cuts are offered, never an empty head or a naked accessory.
	var choices: Array = [Cast.DEFAULT_CUTS[model]]
	for id in [9, 0, 1, 2, 3, 5, 6, 7, 8, 14, 4, 10, 11, 12, 13, 15]:
		if id not in choices:
			choices.append(id)
	return choices


static func fresh(model: int) -> Dictionary:
	var data := DEFAULT.duplicate()
	if model in ORDER:
		data.look = model
		data.haircut = Cast.DEFAULT_CUTS[model]
	return data


static func options(field: String, model: int) -> Array:
	match field:
		"look": return ORDER
		"haircut": return hair_choices(model)
		"shape": return range(SHAPES.size())
		"detail": return range(DETAILS.size())
		"build": return range(FIT.size())
	return range(PALETTES[field].size()) if field in PALETTES else []


static func label(field: String, index: int) -> String:
	match field:
		"look": return TITLES[index]
		"haircut": return HAIR_NAMES[index]
		"shape": return SHAPES[index]
		"detail": return DETAILS[index]
		"build": return FIT[index]
	return str(index)


static func _integer(value: Variant, fallback: int) -> int:
	if (value is float or value is int) and is_finite(value) and value == floor(value) and absf(value) <= 255:
		return int(value)
	return fallback


static func validated(raw: Dictionary) -> Dictionary:
	var result := fresh(_integer(raw.get("look"),Look.BAY))
	for field: String in DEFAULT:
		var value := _integer(raw.get(field),-1)
		if value in options(field, result.look):
			result[field] = value
	return result


## Fixed order and version so that a studio can exchange a single outfit
## with a game on another computer. Never evaluate text from the clipboard.
static func code(data: Dictionary) -> String:
	var clean := validated(data)
	var text := "LB1"
	for i in CODE_FIELDS.size():
		if i%4 == 0:
			text += "-"
		text += SYMBOLS[clean[CODE_FIELDS[i]]]
	return text


static func parse_code(text: String) -> Dictionary:
	var encoded := text.strip_edges().to_upper()
	if encoded.length() != 18 or not encoded.begins_with("LB1-"):
		return {}
	var result := {}
	for i in CODE_FIELDS.size():
		var id := SYMBOLS.find(encoded[4+i+i/4])
		if id == -1:
			return {}
		result[CODE_FIELDS[i]] = id
	# Reject a mismatched field, separator or out-of-range option.
	return result if code(result) == encoded else {}


static func resident(index: int) -> Dictionary:
	return parse_code(RESIDENTS[index][2])


static func resident_index(data: Dictionary) -> int:
	var encoded := code(data)
	for i in RESIDENTS.size():
		if RESIDENTS[i][2] == encoded:
			return i
	return -1


static func randomize_style(data: Dictionary, rng: RandomNumberGenerator) -> void:
	for field: String in DEFAULT:
		if field == "look":
			continue
		var choices := options(field, data.look)
		data[field] = choices[rng.randi_range(0,choices.size()-1)]
	# Reserve contrast for one accent. Dyeing everything independently
	# makes it too easy to lose the silhouette against a street background.
	data.trousers = [1,5,8,9,10][rng.randi_range(0,4)]
	data.shoes = [0,1,2,10][rng.randi_range(0,3)]


static func dress(person: Cast.Appearance, data: Dictionary) -> void:
	person.wear(data.look)
	person.haircut = data.haircut
	person.head_shape = data.shape
	person.skin_detail = data.detail
	person.iris = Color.TRANSPARENT
	person.trim = Color.TRANSPARENT
	person.shoes = Color.TRANSPARENT
	for field: String in PALETTES:
		var index: int = data[field]
		if not index:
			continue
		var color := Color(PALETTES[field][index])
		match field:
			"skin": person.skin = color
			"hair": person.hair = color
			"eyes": person.iris = color
			"jacket": person.top = color
			"trousers": person.lower = color
			"shoes": person.shoes = color
			"trim": person.trim = color


static func original_color(model: int, field: String) -> Color:
	var person := Cast.Appearance.new()
	person.wear(model)
	var slot: int = {"skin":0,"hair":7,"eyes":4,"jacket":8,"trousers":11,"trim":10,"shoes":13}[field]
	return Cast._palette(person)[slot]


func restore(filename := FILE) -> Dictionary:
	path = filename
	active = 0
	for i in SLOTS:
		slots[i] = {}
	if FileAccess.file_exists(path):
		var parsed := JSON.new()
		if parsed.parse(FileAccess.get_file_as_string(path)) == OK and parsed.data is Dictionary:
			var doc: Dictionary = parsed.data
			if doc.get("version") == 1 and doc.get("slots") is Array:
				for i in mini(SLOTS,doc.slots.size()):
					var raw: Variant = doc.slots[i]
					if raw is Dictionary and not raw.is_empty():
						slots[i] = validated(raw)
				active = clampi(_integer(doc.get("active"),0),0,SLOTS-1)
	return DEFAULT.duplicate() if slots[active].is_empty() else slots[active].duplicate()


func save(slot: int, data: Dictionary) -> Error:
	if slot < 0 or slot >= SLOTS:
		return ERR_INVALID_PARAMETER
	var next := slots.duplicate(true)
	next[slot] = validated(data)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version":1,"active":slot,"slots":next},"\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp, path)
	if error == OK:
		active = slot
		slots[slot] = next[slot]
	return error

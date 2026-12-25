extends RefCounted

## One model per slot keeps the number of loaded meshes and MultiMeshes
## bounded. The city seed picks the models, each route's key picks a ticket.
## Do not consume the random stream used for speed and starting position.
const SLOTS := [
	[6, ["mistral"]],
	[4, ["headland_crossover"]],
	[3, ["sunline_taxi"]],
	[2, ["sundial"]],
	[2, ["tamarack"]],
	[2, ["caprietta"]],
	[5, ["juniper", "linara", "arroyo"]],
	[4, ["dunlin", "pacifica_wagon", "saltmarsh"]],
	[3, ["kelp", "agave_lx", "clifftop_4x4"]],
	[3, ["lowtide", "breakwater_pickup", "oriole", "harbor_van", "surfside"]],
	[3, ["kestrel", "alta_rally"]],
	[2, ["glider", "redtail", "solena", "belltower"]],
	[1, ["arcflash", "corona", "fulmar", "meridian_gt", "nacre_barchetta",
			"nerezza", "salt_flat", "vela_spider"]],
]


static func for_seed(traffic_seed: int) -> Array[String]:
	var tickets: Array[String] = []
	for slot in SLOTS:
		var choices: Array = slot[1]
		var index := hash([traffic_seed, choices[0]]) % choices.size()
		for i in slot[0]:
			tickets.append(choices[index])
	return tickets


static func all_models() -> Array[String]:
	var ids: Array[String] = []
	for slot in SLOTS:
		ids.append_array(slot[1])
	return ids

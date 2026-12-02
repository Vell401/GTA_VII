extends RefCounted

const Vehicles := preload("res://scripts/vehicles/vehicle_catalog.gd")


static func catalog() -> Array[Dictionary]:
	return Vehicles.named(Vehicles.CIVILIAN_IDS)

extends Node3D

const Fleet := preload("res://locations/harbor_fleet/bay_fleet.gd")
const Launch := preload("res://locations/harbor_fleet/harbor_launch.gd")
enum Vessel { LAUNCH, FERRY, MADRIGAL, JUNIPER_SOUND }
@export var vessel := Vessel.LAUNCH


func _ready() -> void:
	match vessel:
		Vessel.LAUNCH: Launch.build(self)
		Vessel.FERRY: Fleet.ferry(self)
		Vessel.MADRIGAL: Fleet.feeder(self, "MadrigalRoadstead", "MADRIGAL", 3)
		Vessel.JUNIPER_SOUND: Fleet.feeder(self, "JuniperSound", "JUNIPER SOUND", 8)

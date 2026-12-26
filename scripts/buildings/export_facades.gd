@tool
extends Node3D

## Keep the GLBs as linked scenes. Serialising their editable children
## would embed the imported mesh and concave collision in the district.
const Facades := preload("res://scripts/buildings/facade_finishes.gd")
@export var facades: Dictionary[NodePath, PackedStringArray] = {}


func _ready() -> void:
	var finishes := Facades.new()
	for path in facades:
		var model := get_node_or_null(path) as Node3D
		var entry := facades[path]
		if model and entry.size() == 2:
			finishes.apply(model, entry[0], entry[1])

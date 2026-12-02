class_name CityDef
extends Resource

@export var id: StringName = &""
@export var sky_palettes: PackedColorArray = PackedColorArray()
@export var skyline_layers: Array[Texture2D] = []
@export var warmth_cost: int = 0


func is_valid() -> bool:
	if String(id).strip_edges().is_empty():
		return false
	if warmth_cost < 0:
		return false
	return true

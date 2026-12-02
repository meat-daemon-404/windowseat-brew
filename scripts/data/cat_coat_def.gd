class_name CatCoatDef
extends Resource

@export var id: StringName = &""
@export var palette_tex: Texture2D = null
@export var mark_tex: Texture2D = null
@export var personality: StringName = &"calm"
@export var warmth_cost: int = 0


func is_valid() -> bool:
	if String(id).strip_edges().is_empty():
		return false
	if warmth_cost < 0:
		return false
	return true

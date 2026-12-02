class_name FurnitureDef
extends Resource

const VALID_ZONES: PackedStringArray = [
	"windowsill",
	"counter",
	"floor",
	"wall",
	"ceiling",
]

@export var id: StringName = &""
@export var zone: StringName = &"windowsill"
@export var grid_size: Vector2i = Vector2i(1, 1)
@export var warmth_cost: int = 0
@export var glow_color: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var sprite: Texture2D = null
@export var is_core: bool = true


func is_valid() -> bool:
	if String(id).strip_edges().is_empty():
		return false
	if not VALID_ZONES.has(String(zone)):
		return false
	if grid_size.x <= 0 or grid_size.y <= 0:
		return false
	if warmth_cost < 0:
		return false
	return true

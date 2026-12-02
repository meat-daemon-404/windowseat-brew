class_name ContentRegistry
extends RefCounted

var furniture: Dictionary = {}
var cat_coats: Dictionary = {}
var cities: Dictionary = {}


func register_furniture(def: FurnitureDef) -> bool:
	if def == null or not def.is_valid():
		return false
	furniture[String(def.id)] = def
	return true


func register_cat_coat(def: CatCoatDef) -> bool:
	if def == null or not def.is_valid():
		return false
	cat_coats[String(def.id)] = def
	return true


func register_city(def: CityDef) -> bool:
	if def == null or not def.is_valid():
		return false
	cities[String(def.id)] = def
	return true


func has_furniture(id: String) -> bool:
	return furniture.has(id)


func has_cat_coat(id: String) -> bool:
	return cat_coats.has(id)


func has_city(id: String) -> bool:
	return cities.has(id)


func has_any_unlockable(id: String) -> bool:
	return furniture.has(id) or cat_coats.has(id) or cities.has(id)


static func create_m1_default() -> ContentRegistry:
	var reg := ContentRegistry.new()

	var lamp := FurnitureDef.new()
	lamp.id = &"pendant_lamp_warm"
	lamp.zone = &"ceiling"
	lamp.grid_size = Vector2i(2, 2)
	lamp.warmth_cost = 0
	lamp.glow_color = Color(1.0, 0.72, 0.36, 1.0)
	reg.register_furniture(lamp)

	var mug := FurnitureDef.new()
	mug.id = &"pour_over_mug"
	mug.zone = &"windowsill"
	mug.grid_size = Vector2i(1, 1)
	mug.warmth_cost = 0
	reg.register_furniture(mug)

	var plant := FurnitureDef.new()
	plant.id = &"potted_ivy"
	plant.zone = &"windowsill"
	plant.grid_size = Vector2i(1, 2)
	plant.warmth_cost = 0
	reg.register_furniture(plant)

	var cat := CatCoatDef.new()
	cat.id = &"orange_tabby"
	cat.personality = &"sleepy"
	cat.warmth_cost = 0
	reg.register_cat_coat(cat)

	var city := CityDef.new()
	city.id = &"old_town"
	city.sky_palettes = PackedColorArray([
		Color(0.11, 0.14, 0.22, 1.0),
		Color(0.24, 0.20, 0.28, 1.0),
		Color(0.45, 0.28, 0.24, 1.0),
		Color(0.08, 0.10, 0.16, 1.0),
	])
	city.warmth_cost = 0
	reg.register_city(city)

	return reg

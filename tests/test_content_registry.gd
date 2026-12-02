extends GutTest


func test_furniture_def_validates_five_spec_zones() -> void:
	for zone in ["windowsill", "counter", "floor", "wall", "ceiling"]:
		var item := FurnitureDef.new()
		item.id = StringName("test_" + zone)
		item.zone = StringName(zone)
		item.grid_size = Vector2i(2, 2)
		item.warmth_cost = 50
		assert_true(item.is_valid(), "Zone '%s' must be accepted" % zone)

	var invalid_zone := FurnitureDef.new()
	invalid_zone.id = &"bad_roof"
	invalid_zone.zone = &"roof"
	invalid_zone.grid_size = Vector2i(1, 1)
	assert_false(invalid_zone.is_valid(), "Unknown zone must be rejected")

	var invalid_size := FurnitureDef.new()
	invalid_size.id = &"bad_size"
	invalid_size.zone = &"floor"
	invalid_size.grid_size = Vector2i(0, 2)
	assert_false(invalid_size.is_valid(), "Non-positive grid_size must be rejected")


func test_content_registry_tracks_known_ids_and_rejects_invalid_defs() -> void:
	var reg := ContentRegistry.create_m1_default()
	assert_true(reg.has_city("old_town"))
	assert_true(reg.has_cat_coat("orange_tabby"))
	assert_true(reg.has_furniture("pendant_lamp_warm"))
	assert_true(reg.has_any_unlockable("old_town"))
	assert_false(reg.has_any_unlockable("unknown_dlc_item_999"))

	var bad_cat := CatCoatDef.new()
	bad_cat.id = &""
	assert_false(reg.register_cat_coat(bad_cat), "Empty ID cat must fail registration")

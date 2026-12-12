extends GutTest

var _tmp_dir: String = ""
var _registry: ContentRegistry = null


func before_each() -> void:
	_registry = ContentRegistry.create_m1_default()
	_tmp_dir = "user://gut_save_tests_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_tmp_dir)


func after_each() -> void:
	if _tmp_dir.is_empty():
		return
	var dir := DirAccess.open(_tmp_dir)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				dir.remove(fname)
			fname = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(_tmp_dir)


func test_atomic_save_roundtrip_and_backup_creation() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)

	var state := SaveSchema.create_default()
	state["warmth"] = 320
	state["weather_id"] = "snow"
	state["window_prefs"]["power_save"] = true
	assert_true(mgr.save_atomic(state))
	assert_true(FileAccess.file_exists(path))
	assert_false(FileAccess.file_exists(path + ".tmp"), ".tmp must not remain after atomic replace")

	# Second save must populate .bak with previous valid version (warmth = 320)
	state["warmth"] = 500
	assert_true(mgr.save_atomic(state))
	assert_true(FileAccess.file_exists(path + ".bak"), ".bak must exist after second save")

	var reloaded := mgr.load_save()
	assert_eq(reloaded["warmth"], 500)
	assert_eq(reloaded["weather_id"], "snow")
	assert_true(reloaded["window_prefs"]["power_save"])


func test_corrupted_primary_falls_back_to_bak() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)
	watch_signals(mgr)

	var v1 := SaveSchema.create_default()
	v1["warmth"] = 410
	assert_true(mgr.save_atomic(v1))
	var v2 := v1.duplicate(true)
	v2["warmth"] = 999
	assert_true(mgr.save_atomic(v2))

	# Truncate primary save to simulate crash corruption
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ \"version\": 1, \"warmth\": ")
	f.close()

	var recovered := mgr.load_save()
	assert_eq(recovered["warmth"], 410, "Must roll back to .bak value")
	assert_signal_emitted(mgr, "save_recovered_from_backup")


func test_both_corrupted_resets_cleanly_without_crash() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)
	watch_signals(mgr)

	for target in [path, path + ".bak"]:
		var f := FileAccess.open(target, FileAccess.WRITE)
		f.store_string("not valid json!!!")
		f.close()

	var loaded := mgr.load_save()
	assert_eq(loaded["version"], SaveSchema.CURRENT_VERSION)
	assert_eq(loaded["warmth"], 0)
	assert_eq(loaded["presets"].size(), 3)
	assert_signal_emitted(mgr, "save_reset_to_default")


func test_unknown_ids_are_ignored_without_wiping_valid_data() -> void:
	var raw := SaveSchema.create_default()
	raw["warmth"] = 777
	raw["city_id"] = "future_mars_station"
	raw["unlocked_ids"] = ["old_town", "pendant_lamp_warm", "unknown_v2_chair"]
	raw["cats"] = [
		{"coat_id": "orange_tabby", "accessory": "scarf"},
		{"coat_id": "unknown_cyber_cat", "accessory": "visor"},
	]
	raw["presets"][0]["items"] = [
		{"id": "pendant_lamp_warm", "zone": "ceiling", "x": 4, "y": 1, "flip_h": false},
		{"id": "deleted_mod_prop", "zone": "floor", "x": 2, "y": 2, "flip_h": true},
	]

	var clean := SaveSchema.sanitize(raw, _registry)
	assert_eq(clean["warmth"], 777, "Valid warmth must be preserved")
	assert_eq(clean["city_id"], "old_town", "Unknown city falls back to default")
	assert_eq(clean["unlocked_ids"], ["old_town", "pendant_lamp_warm"])
	assert_eq(clean["cats"].size(), 1)
	assert_eq(clean["cats"][0]["coat_id"], "orange_tabby")
	assert_eq(clean["presets"][0]["items"].size(), 1)
	assert_eq(clean["presets"][0]["items"][0]["id"], "pendant_lamp_warm")


func test_save_after_corrupted_primary_preserves_valid_backup() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)

	var v1 := SaveSchema.create_default()
	v1["warmth"] = 410
	assert_true(mgr.save_atomic(v1))
	var v2 := v1.duplicate(true)
	v2["warmth"] = 999
	assert_true(mgr.save_atomic(v2))

	# Corrupt primary save while .bak still holds warmth = 410
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ \"version\": 1, \"warmth\": ")
	f.close()

	var recovered := mgr.load_save()
	assert_eq(recovered["warmth"], 410)

	# Next save while primary is corrupted must NOT overwrite .bak with corrupted primary
	recovered["warmth"] = 425
	assert_true(mgr.save_atomic(recovered))
	assert_false(FileAccess.file_exists(path + ".tmp"))
	assert_false(FileAccess.file_exists(path + ".bak.tmp"))

	var primary_text := FileAccess.get_file_as_string(path)
	var primary_parsed: Variant = JSON.parse_string(primary_text)
	assert_true(primary_parsed is Dictionary)
	assert_eq(int(primary_parsed["warmth"]), 425)

	var bak_text := FileAccess.get_file_as_string(path + ".bak")
	var bak_parsed: Variant = JSON.parse_string(bak_text)
	assert_true(bak_parsed is Dictionary, ".bak must remain valid JSON after saving over corrupted primary")
	assert_eq(int(bak_parsed["warmth"]), 410, ".bak must preserve prior valid state (410)")


func test_sanitize_handles_explicit_null_and_wrong_typed_json_values() -> void:
	var json_str := """
	{
		"version": null,
		"warmth": null,
		"active_preset": {},
		"city_id": null,
		"weather_id": [],
		"time_mode": 123,
		"unlocked_ids": [null, {}, 42, "old_town"],
		"cats": [
			{"coat_id": null, "accessory": null},
			{"coat_id": "orange_tabby", "accessory": []}
		],
		"presets": [
			{
				"name": null,
				"items": [
					{"id": null, "zone": null, "x": null, "y": {}, "flip_h": "yes", "z_offset": []},
					{"id": "pendant_lamp_warm", "zone": null, "x": null, "y": {}, "flip_h": "yes", "z_offset": []}
				]
			}
		],
		"mixer_volumes": {
			"lofi": null,
			"rain": "loud",
			"fireplace": [],
			"steam": {},
			"purr": 0.8,
			"muted": {}
		},
		"window_prefs": {
			"mode": null,
			"width_ratio": {},
			"height_ratio": null,
			"always_on_top": "no",
			"power_save": 1,
			"fps_cap_mode": [],
			"locale": null,
			"cat_window_hop": null,
			"cat_glass_knock": []
		},
		"achievements_pending": [null, {}, [], 99, "first_cup"]
	}
	"""
	var parsed: Variant = JSON.parse_string(json_str)
	assert_true(parsed is Dictionary)

	var clean_reg := SaveSchema.sanitize(parsed, _registry)
	assert_eq(clean_reg["warmth"], 0)
	assert_eq(clean_reg["active_preset"], 0)
	assert_eq(clean_reg["city_id"], "old_town")
	assert_eq(clean_reg["weather_id"], "rain")
	assert_eq(clean_reg["time_mode"], "realtime")
	assert_eq(clean_reg["unlocked_ids"], ["old_town"])
	assert_eq(clean_reg["cats"].size(), 1)
	assert_eq(clean_reg["cats"][0]["coat_id"], "orange_tabby")
	assert_eq(clean_reg["cats"][0]["accessory"], "")
	assert_eq(clean_reg["presets"][0]["name"], "Preset 1")
	assert_eq(clean_reg["presets"][0]["items"].size(), 1)
	assert_eq(clean_reg["presets"][0]["items"][0]["zone"], "windowsill")
	assert_eq(clean_reg["presets"][0]["items"][0]["x"], 0)
	assert_eq(clean_reg["presets"][0]["items"][0]["y"], 0)
	assert_false(clean_reg["presets"][0]["items"][0]["flip_h"])
	assert_eq(clean_reg["presets"][0]["items"][0]["z_offset"], 0)
	assert_almost_eq(clean_reg["mixer_volumes"]["lofi"], 0.65, 0.001)
	assert_almost_eq(clean_reg["mixer_volumes"]["rain"], 0.70, 0.001)
	assert_almost_eq(clean_reg["mixer_volumes"]["purr"], 0.80, 0.001)
	assert_false(clean_reg["mixer_volumes"]["muted"])
	assert_eq(clean_reg["window_prefs"]["mode"], "companion_bar")
	assert_almost_eq(clean_reg["window_prefs"]["width_ratio"], 0.78, 0.001)
	assert_almost_eq(clean_reg["window_prefs"]["height_ratio"], 0.20, 0.001)
	assert_true(clean_reg["window_prefs"]["always_on_top"])
	assert_false(clean_reg["window_prefs"]["power_save"])
	assert_eq(clean_reg["window_prefs"]["fps_cap_mode"], "auto")
	assert_eq(clean_reg["window_prefs"]["locale"], "zh_CN")
	assert_true(clean_reg["window_prefs"]["cat_window_hop"])
	assert_true(clean_reg["window_prefs"]["cat_glass_knock"])
	assert_eq(clean_reg["achievements_pending"], ["first_cup"])

	# Also verify without registry so null/non-string entries never turn into "<null>"
	var clean_noreg := SaveSchema.sanitize(parsed, null)
	assert_eq(clean_noreg["city_id"], "old_town")
	assert_eq(clean_noreg["unlocked_ids"], ["old_town"])
	assert_eq(clean_noreg["achievements_pending"], ["first_cup"])


func _write_json_file(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_metadata_only_primary_cannot_displace_a_valid_backup() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)
	watch_signals(mgr)

	var previous := '{"warmth": 410, "window_prefs": {"locale": "en"}}'
	_write_json_file(path, '{"version": 1}')
	_write_json_file(path + ".bak", previous)

	var recovered := mgr.load_save()
	assert_signal_emitted(mgr, "save_recovered_from_backup")
	assert_eq(recovered["warmth"], 410)
	assert_eq(recovered["window_prefs"]["locale"], "en")
	assert_true(mgr.save_atomic())
	assert_eq(FileAccess.get_file_as_string(path + ".bak"), previous)
	assert_eq(mgr.load_save()["warmth"], 410)


func test_unrelated_json_is_not_a_recovery_source() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)
	watch_signals(mgr)
	_write_json_file(path + ".bak", '{"other": 17}')

	assert_eq(mgr.load_save()["warmth"], 0)
	assert_signal_emitted(mgr, "save_reset_to_default")
	assert_signal_not_emitted(mgr, "save_recovered_from_backup")


func test_partial_unversioned_save_still_takes_precedence_and_rotates() -> void:
	var path := _tmp_dir.path_join("save.json")
	var mgr: SaveManager = add_child_autofree(SaveManager.new())
	mgr.configure(path, _registry)
	var partial := '{"window_prefs": {"rain_intensity": 0.2}, "other": 17}'
	_write_json_file(path, partial)
	_write_json_file(path + ".bak", '{"warmth": 410}')

	var state := mgr.load_save()
	assert_almost_eq(state["window_prefs"]["rain_intensity"], 0.2, 0.001)
	assert_eq(state["warmth"], 0)
	assert_true(mgr.save_atomic())
	assert_eq(FileAccess.get_file_as_string(path + ".bak"), partial)

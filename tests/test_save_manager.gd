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

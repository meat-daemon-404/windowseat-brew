class_name SaveSchema
extends RefCounted

const CURRENT_VERSION: int = 1
const PRESET_COUNT: int = 3

const VALID_WEATHERS: PackedStringArray = ["clear_stars", "rain", "petals", "snow"]
const VALID_TIME_MODES: PackedStringArray = ["realtime", "dawn", "afternoon", "dusk", "night"]
const VALID_WINDOW_MODES: PackedStringArray = ["companion_bar", "full_window", "edge_cat"]
const VALID_FPS_MODES: PackedStringArray = ["auto", "30", "60"]
const VALID_LOCALES: PackedStringArray = ["zh_CN", "en", "ja"]


static func create_default() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"warmth": 0,
		"active_preset": 0,
		"presets": [
			{"name": "Preset 1", "items": []},
			{"name": "Preset 2", "items": []},
			{"name": "Preset 3", "items": []},
		],
		"unlocked_ids": ["old_town", "orange_tabby", "pendant_lamp_warm", "pour_over_mug", "potted_ivy"],
		"cats": [
			{"coat_id": "orange_tabby", "accessory": ""},
		],
		"city_id": "old_town",
		"weather_id": "rain",
		"time_mode": "realtime",
		"mixer_volumes": {
			"lofi": 0.65,
			"rain": 0.70,
			"fireplace": 0.45,
			"steam": 0.35,
			"purr": 0.50,
			"muted": false,
		},
		"window_prefs": {
			"mode": "companion_bar",
			"width_ratio": 0.78,
			"height_ratio": 0.20,
			"always_on_top": true,
			"power_save": false,
			"fps_cap_mode": "auto",
			"locale": "zh_CN",
			"cat_window_hop": true,
			"cat_glass_knock": true,
		},
		"achievements_pending": [],
	}


static func sanitize(raw: Dictionary, registry: ContentRegistry = null) -> Dictionary:
	var result := create_default()
	if raw.is_empty():
		return result

	result["version"] = CURRENT_VERSION
	result["warmth"] = maxi(0, int(raw.get("warmth", 0)))
	result["active_preset"] = clampi(int(raw.get("active_preset", 0)), 0, PRESET_COUNT - 1)

	# City
	var raw_city := str(raw.get("city_id", "old_town"))
	if registry == null or registry.has_city(raw_city):
		result["city_id"] = raw_city

	# Weather & Time mode
	var raw_weather := str(raw.get("weather_id", "rain"))
	if VALID_WEATHERS.has(raw_weather):
		result["weather_id"] = raw_weather

	var raw_time := str(raw.get("time_mode", "realtime"))
	if VALID_TIME_MODES.has(raw_time):
		result["time_mode"] = raw_time

	# Unlocked IDs (deduplicated, unknown IDs ignored)
	if raw.get("unlocked_ids") is Array:
		var clean_unlocked: Array[String] = []
		var seen: Dictionary = {}
		for entry in raw["unlocked_ids"]:
			var id_str := str(entry)
			if seen.has(id_str):
				continue
			if registry != null and not registry.has_any_unlockable(id_str):
				continue
			seen[id_str] = true
			clean_unlocked.append(id_str)
		if not clean_unlocked.is_empty():
			result["unlocked_ids"] = clean_unlocked

	# Cats (max 3 on screen per spec §2.2, unknown coats ignored)
	if raw.get("cats") is Array:
		var clean_cats: Array = []
		for entry in raw["cats"]:
			if not (entry is Dictionary):
				continue
			var coat_id := str(entry.get("coat_id", ""))
			if coat_id.is_empty():
				continue
			if registry != null and not registry.has_cat_coat(coat_id):
				continue
			clean_cats.append({
				"coat_id": coat_id,
				"accessory": str(entry.get("accessory", "")),
			})
			if clean_cats.size() >= 3:
				break
		if not clean_cats.is_empty():
			result["cats"] = clean_cats

	# Presets (always 3 slots, unknown furniture ignored)
	if raw.get("presets") is Array:
		var raw_presets: Array = raw["presets"]
		for i in range(PRESET_COUNT):
			if i >= raw_presets.size() or not (raw_presets[i] is Dictionary):
				continue
			var src_preset: Dictionary = raw_presets[i]
			var clean_items: Array = []
			if src_preset.get("items") is Array:
				for item in src_preset["items"]:
					if not (item is Dictionary):
						continue
					var fid := str(item.get("id", ""))
					if fid.is_empty():
						continue
					if registry != null and not registry.has_furniture(fid):
						continue
					clean_items.append({
						"id": fid,
						"zone": str(item.get("zone", "windowsill")),
						"x": int(item.get("x", 0)),
						"y": int(item.get("y", 0)),
						"flip_h": bool(item.get("flip_h", false)),
						"z_offset": int(item.get("z_offset", 0)),
					})
			result["presets"][i] = {
				"name": str(src_preset.get("name", "Preset %d" % (i + 1))),
				"items": clean_items,
			}

	# Mixer volumes
	if raw.get("mixer_volumes") is Dictionary:
		var mv: Dictionary = raw["mixer_volumes"]
		for track in ["lofi", "rain", "fireplace", "steam", "purr"]:
			result["mixer_volumes"][track] = clampf(float(mv.get(track, result["mixer_volumes"][track])), 0.0, 1.0)
		result["mixer_volumes"]["muted"] = bool(mv.get("muted", false))

	# Window prefs
	if raw.get("window_prefs") is Dictionary:
		var wp: Dictionary = raw["window_prefs"]
		var mode := str(wp.get("mode", "companion_bar"))
		if VALID_WINDOW_MODES.has(mode):
			result["window_prefs"]["mode"] = mode
		result["window_prefs"]["width_ratio"] = clampf(float(wp.get("width_ratio", 0.78)), 0.60, 1.00)
		result["window_prefs"]["height_ratio"] = clampf(float(wp.get("height_ratio", 0.20)), 0.16, 0.22)
		result["window_prefs"]["always_on_top"] = bool(wp.get("always_on_top", true))
		result["window_prefs"]["power_save"] = bool(wp.get("power_save", false))
		var fps_mode := str(wp.get("fps_cap_mode", "auto"))
		if VALID_FPS_MODES.has(fps_mode):
			result["window_prefs"]["fps_cap_mode"] = fps_mode
		var loc := str(wp.get("locale", "zh_CN"))
		if VALID_LOCALES.has(loc):
			result["window_prefs"]["locale"] = loc
		result["window_prefs"]["cat_window_hop"] = bool(wp.get("cat_window_hop", true))
		result["window_prefs"]["cat_glass_knock"] = bool(wp.get("cat_glass_knock", true))

	# Pending Steam achievements
	if raw.get("achievements_pending") is Array:
		var pending: Array[String] = []
		var seen_ach: Dictionary = {}
		for a in raw["achievements_pending"]:
			var aid := str(a)
			if not aid.is_empty() and not seen_ach.has(aid):
				seen_ach[aid] = true
				pending.append(aid)
		result["achievements_pending"] = pending

	return result

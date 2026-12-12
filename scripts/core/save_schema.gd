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
			"rain_intensity": 0.75,
			"fps_cap_mode": "auto",
			"locale": "zh_CN",
			"cat_window_hop": true,
			"cat_glass_knock": true,
		},
		"achievements_pending": [],
	}


static func _as_int(v: Variant, fallback: int) -> int:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
		var f := float(v)
		if is_finite(f):
			return int(v)
	return fallback


static func _as_float(v: Variant, fallback: float) -> float:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
		var f := float(v)
		if is_finite(f):
			return f
	return fallback


static func _as_string(v: Variant, fallback: String) -> String:
	if v is String:
		return v
	if v is StringName:
		return String(v)
	return fallback


static func _as_bool(v: Variant, fallback: bool) -> bool:
	if v is bool:
		return v
	return fallback


static func sanitize(raw: Dictionary, registry: ContentRegistry = null) -> Dictionary:
	var result := create_default()
	if raw.is_empty():
		return result

	result["version"] = CURRENT_VERSION
	result["warmth"] = maxi(0, _as_int(raw.get("warmth", 0), 0))
	result["active_preset"] = clampi(_as_int(raw.get("active_preset", 0), 0), 0, PRESET_COUNT - 1)

	# City
	var raw_city := _as_string(raw.get("city_id", "old_town"), "old_town")
	if not raw_city.is_empty() and (registry == null or registry.has_city(raw_city)):
		result["city_id"] = raw_city

	# Weather & Time mode
	var raw_weather := _as_string(raw.get("weather_id", "rain"), "rain")
	if VALID_WEATHERS.has(raw_weather):
		result["weather_id"] = raw_weather

	var raw_time := _as_string(raw.get("time_mode", "realtime"), "realtime")
	if VALID_TIME_MODES.has(raw_time):
		result["time_mode"] = raw_time

	# Unlocked IDs (deduplicated, unknown IDs ignored)
	if raw.get("unlocked_ids") is Array:
		var clean_unlocked: Array[String] = []
		var seen: Dictionary = {}
		for entry in raw["unlocked_ids"]:
			var id_str := _as_string(entry, "")
			if id_str.is_empty() or seen.has(id_str):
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
			var coat_id := _as_string(entry.get("coat_id", ""), "")
			if coat_id.is_empty():
				continue
			if registry != null and not registry.has_cat_coat(coat_id):
				continue
			clean_cats.append({
				"coat_id": coat_id,
				"accessory": _as_string(entry.get("accessory", ""), ""),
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
					var fid := _as_string(item.get("id", ""), "")
					if fid.is_empty():
						continue
					if registry != null and not registry.has_furniture(fid):
						continue
					var zone := _as_string(item.get("zone", "windowsill"), "windowsill")
					if zone.is_empty():
						zone = "windowsill"
					clean_items.append({
						"id": fid,
						"zone": zone,
						"x": _as_int(item.get("x", 0), 0),
						"y": _as_int(item.get("y", 0), 0),
						"flip_h": _as_bool(item.get("flip_h", false), false),
						"z_offset": _as_int(item.get("z_offset", 0), 0),
					})
			var default_preset_name := "Preset %d" % (i + 1)
			result["presets"][i] = {
				"name": _as_string(src_preset.get("name", default_preset_name), default_preset_name),
				"items": clean_items,
			}

	# Mixer volumes
	if raw.get("mixer_volumes") is Dictionary:
		var mv: Dictionary = raw["mixer_volumes"]
		for track in ["lofi", "rain", "fireplace", "steam", "purr"]:
			var default_vol: float = result["mixer_volumes"][track]
			result["mixer_volumes"][track] = clampf(_as_float(mv.get(track, default_vol), default_vol), 0.0, 1.0)
		result["mixer_volumes"]["muted"] = _as_bool(mv.get("muted", false), false)

	# Window prefs
	if raw.get("window_prefs") is Dictionary:
		var wp: Dictionary = raw["window_prefs"]
		var mode := _as_string(wp.get("mode", "companion_bar"), "companion_bar")
		if VALID_WINDOW_MODES.has(mode):
			result["window_prefs"]["mode"] = mode
		result["window_prefs"]["width_ratio"] = clampf(_as_float(wp.get("width_ratio", 0.78), 0.78), 0.60, 1.00)
		result["window_prefs"]["height_ratio"] = clampf(_as_float(wp.get("height_ratio", 0.20), 0.20), 0.16, 0.22)
		result["window_prefs"]["always_on_top"] = _as_bool(wp.get("always_on_top", true), true)
		result["window_prefs"]["power_save"] = _as_bool(wp.get("power_save", false), false)
		var rain := _as_float(wp.get("rain_intensity"), result["window_prefs"]["rain_intensity"])
		result["window_prefs"]["rain_intensity"] = clampf(rain, 0.0, 1.0)
		var fps_mode := _as_string(wp.get("fps_cap_mode", "auto"), "auto")
		if VALID_FPS_MODES.has(fps_mode):
			result["window_prefs"]["fps_cap_mode"] = fps_mode
		var loc := _as_string(wp.get("locale", "zh_CN"), "zh_CN")
		if VALID_LOCALES.has(loc):
			result["window_prefs"]["locale"] = loc
		result["window_prefs"]["cat_window_hop"] = _as_bool(wp.get("cat_window_hop", true), true)
		result["window_prefs"]["cat_glass_knock"] = _as_bool(wp.get("cat_glass_knock", true), true)

	# Pending Steam achievements
	if raw.get("achievements_pending") is Array:
		var pending: Array[String] = []
		var seen_ach: Dictionary = {}
		for a in raw["achievements_pending"]:
			var aid := _as_string(a, "")
			if not aid.is_empty() and not seen_ach.has(aid):
				seen_ach[aid] = true
				pending.append(aid)
		result["achievements_pending"] = pending

	return result

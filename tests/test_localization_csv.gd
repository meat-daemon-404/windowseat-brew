extends GutTest

const CSV_PATH := "res://localization/translations.csv"
const REQUIRED_LOCALES := ["zh_CN", "en", "ja"]
const REQUIRED_KEYS := [
	"APP_TITLE",
	"TRAY_EXPAND_FULL",
	"TRAY_DOCK_BAR",
	"TRAY_EDGE_CAT",
	"TRAY_TOGGLE_ON_TOP",
	"TRAY_RESET_POSITION",
	"TRAY_QUIT",
	"HUD_MODE_BAR",
	"HUD_MODE_FULL",
	"HUD_MODE_EDGE_CAT",
	"HUD_POWER_SAVE",
	"HUD_RAIN_LABEL",
	"TOAST_LOW_FPS_POWER_SAVE",
	"TOAST_SAVE_RECOVERED",
	"TOAST_SAVE_RESET",
]


func test_translations_csv_exists_and_has_no_missing_cells() -> void:
	assert_true(FileAccess.file_exists(CSV_PATH), "translations.csv must exist")
	var file := FileAccess.open(CSV_PATH, FileAccess.READ)
	assert_not_null(file, "translations.csv must be readable")

	var header: PackedStringArray = file.get_csv_line()
	assert_eq(header.size(), 4, "Header must contain keys + 3 locales")
	assert_eq(header[0], "keys")
	for i in range(REQUIRED_LOCALES.size()):
		assert_eq(header[i + 1], REQUIRED_LOCALES[i], "Locale column mismatch at index %d" % i)

	var seen_keys: Dictionary = {}
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 0 or (row.size() == 1 and row[0].strip_edges() == ""):
			continue
		assert_eq(row.size(), 4, "Row for key '%s' must have 4 columns" % row[0])
		var key := row[0].strip_edges()
		assert_false(seen_keys.has(key), "Duplicate translation key: %s" % key)
		seen_keys[key] = true
		for col in range(1, 4):
			assert_ne(row[col].strip_edges(), "", "Empty translation for key '%s' in locale '%s'" % [key, REQUIRED_LOCALES[col - 1]])

	for req_key in REQUIRED_KEYS:
		assert_true(seen_keys.has(req_key), "Missing required M1 key: %s" % req_key)

# Run against an all-resources export with no raw CSV include filter:
# godot --headless --main-pack /path/to/game.pck --script "$PWD/tests/smoke_exported_locales.gd"
extends SceneTree


func _initialize() -> void:
	_check_pack.call_deferred()


func _check_pack() -> void:
	if FileAccess.file_exists("res://localization/translations.csv"):
		printerr("Expected an export containing only compiled translations, not the source CSV.")
		quit(2)
		return

	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var main := scene.instantiate() as MainController
	main.save_file_path = "user://locale_smoke_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	var expected := {"zh_CN": "陪伴条", "en": "Bar", "ja": "バー"}
	var button := main.get_node("UI/FloatingHUD/TopBar/BtnBar") as Button
	var failed: bool = button.text != expected["zh_CN"]
	if failed:
		printerr("Expected the default HUD label at startup, got: ", button.text)
	for locale in expected:
		TranslationServer.set_locale(locale)
		if main.tr("HUD_MODE_BAR") != expected[locale]:
			printerr("Missing exported HUD translation for ", locale)
			failed = true
	quit(1 if failed else 0)

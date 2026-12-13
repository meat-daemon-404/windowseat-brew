extends GutTest

var _tmp_dir: String = ""
var _saved_locale: String = ""


func before_each() -> void:
	_saved_locale = TranslationServer.get_locale()
	_tmp_dir = "user://gut_main_wiring_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_tmp_dir)


func after_each() -> void:
	if not _saved_locale.is_empty():
		TranslationServer.set_locale(_saved_locale)
	if not _tmp_dir.is_empty():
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
	_tmp_dir = ""


func test_main_scene_has_spec_six_layer_render_order_and_wires_shaders() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed, "scenes/main.tscn must exist and load")
	if packed == null:
		return

	var root := packed.instantiate()
	add_child_autofree(root)

	var expected_layers := [
		"CityBackdrop",
		"GlassFX",
		"Interior",
		"CatsAndProps",
		"WarmLight",
		"UI",
	]
	var prev_idx := -1
	for layer_name in expected_layers:
		var node := root.get_node_or_null(layer_name)
		assert_not_null(node, "Missing required render layer: %s" % layer_name)
		var idx := node.get_index()
		assert_gt(idx, prev_idx, "Layer '%s' is out of spec order" % layer_name)
		prev_idx = idx

	var rain_rect := root.get_node_or_null("GlassFX/RainGlassRect") as ColorRect
	assert_not_null(rain_rect, "GlassFX/RainGlassRect must exist")
	assert_true(rain_rect.material is ShaderMaterial)

	var glow_rect := root.get_node_or_null("WarmLight/LampGlowRect") as ColorRect
	assert_not_null(glow_rect, "WarmLight/LampGlowRect must exist")
	assert_true(glow_rect.material is ShaderMaterial)

	# Toggling power_save via MainController propagates to both shaders
	root.call("set_power_save_enabled", true)
	assert_true(bool((rain_rect.material as ShaderMaterial).get_shader_parameter("power_save")))
	assert_true(bool((glow_rect.material as ShaderMaterial).get_shader_parameter("power_save")))

	root.call("set_power_save_enabled", false)
	assert_false(bool((rain_rect.material as ShaderMaterial).get_shader_parameter("power_save")))
	assert_false(bool((glow_rect.material as ShaderMaterial).get_shader_parameter("power_save")))


func test_main_scene_loads_translations_and_resolves_zh_cn_and_en() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed, "scenes/main.tscn must exist and load")
	if packed == null:
		return

	var prev_locale := TranslationServer.get_locale()
	var root := packed.instantiate()
	add_child_autofree(root)

	assert_gte(TranslationServer.get_loaded_locales().size(), 3, "zh_CN, en, ja translations must be loaded")

	TranslationServer.set_locale("zh_CN")
	assert_eq(tr("HUD_MODE_BAR"), "陪伴条")
	assert_eq(tr("TRAY_EXPAND_FULL"), "展开大窗")

	TranslationServer.set_locale("en")
	assert_eq(tr("HUD_MODE_BAR"), "Bar")
	assert_eq(tr("TRAY_EXPAND_FULL"), "Expand Window")

	TranslationServer.set_locale(prev_locale)


func test_rain_glass_bay_uv_rect_updates_on_window_mode_switch() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed, "scenes/main.tscn must exist and load")
	if packed == null:
		return

	var root := packed.instantiate()
	add_child_autofree(root)

	var wm := root.get_node_or_null("WindowManager") as WindowManager
	assert_not_null(wm, "MainController must attach WindowManager child")
	var rain_rect := root.get_node_or_null("GlassFX/RainGlassRect") as ColorRect
	var glow_rect := root.get_node_or_null("WarmLight/LampGlowRect") as ColorRect
	assert_not_null(rain_rect)
	assert_not_null(glow_rect)
	var rain_mat := rain_rect.material as ShaderMaterial
	assert_not_null(rain_mat)
	var glow_mat := glow_rect.material as ShaderMaterial
	assert_not_null(glow_mat)

	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	var full_uv := rain_mat.get_shader_parameter("bay_uv_rect") as Vector4
	assert_almost_eq(full_uv.x, 0.08, 0.001)
	assert_almost_eq(full_uv.y, 0.08, 0.001)
	assert_almost_eq(full_uv.z, 0.84, 0.001)
	assert_almost_eq(full_uv.w, 0.64, 0.001)
	var full_glow_bay := glow_mat.get_shader_parameter("bay_uv_rect") as Vector4
	assert_almost_eq(full_glow_bay.x, 0.08, 0.001)
	assert_almost_eq(full_glow_bay.y, 0.08, 0.001)
	assert_almost_eq(full_glow_bay.z, 0.84, 0.001)
	assert_almost_eq(full_glow_bay.w, 0.64, 0.001)
	var full_glow_sill := glow_mat.get_shader_parameter("sill_uv_rect") as Vector4
	assert_almost_eq(full_glow_sill.x, 0.02, 0.001)
	assert_almost_eq(full_glow_sill.y, 0.70, 0.001)
	assert_almost_eq(full_glow_sill.z, 0.96, 0.001)
	assert_almost_eq(full_glow_sill.w, 0.30, 0.001)
	assert_true(rain_rect.visible)
	assert_true(glow_rect.visible)

	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	var bar_uv := rain_mat.get_shader_parameter("bay_uv_rect") as Vector4
	assert_almost_eq(bar_uv.x, 0.18, 0.001)
	assert_almost_eq(bar_uv.y, 0.16, 0.001)
	assert_almost_eq(bar_uv.z, 0.64, 0.001)
	assert_almost_eq(bar_uv.w, 0.64, 0.001)
	var bar_glow_bay := glow_mat.get_shader_parameter("bay_uv_rect") as Vector4
	assert_almost_eq(bar_glow_bay.x, 0.18, 0.001)
	assert_almost_eq(bar_glow_bay.y, 0.16, 0.001)
	assert_almost_eq(bar_glow_bay.z, 0.64, 0.001)
	assert_almost_eq(bar_glow_bay.w, 0.64, 0.001)
	var bar_glow_sill := glow_mat.get_shader_parameter("sill_uv_rect") as Vector4
	assert_almost_eq(bar_glow_sill.x, 0.02, 0.001)
	assert_almost_eq(bar_glow_sill.y, 0.78, 0.001)
	assert_almost_eq(bar_glow_sill.z, 0.96, 0.001)
	assert_almost_eq(bar_glow_sill.w, 0.22, 0.001)
	assert_true(rain_rect.visible)
	assert_true(glow_rect.visible)

	wm.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT)
	assert_false(rain_rect.visible, "RainGlassRect must hide in EDGE_CAT mode")
	assert_false(glow_rect.visible, "LampGlowRect must hide in EDGE_CAT mode")

	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	assert_true(rain_rect.visible)
	assert_true(glow_rect.visible)


func test_main_scene_leaves_zero_orphan_nodes_when_freed() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed, "scenes/main.tscn must exist and load")
	if packed == null:
		return

	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var root := packed.instantiate()
	add_child(root)
	root.call("set_power_save_enabled", true)
	var wm := root.get_node_or_null("WindowManager") as WindowManager
	if wm != null:
		wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
		wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	remove_child(root)
	root.free()

	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	assert_eq(orphans_after, orphans_before, "Instantiating and freeing main.tscn must leave zero orphan nodes")


func test_window_manager_hud_visible_resyncs_after_full_window_mouse_exit() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed, "scenes/main.tscn must exist and load")
	if packed == null:
		return

	var root := packed.instantiate()
	add_child_autofree(root)

	var wm := root.get_node_or_null("WindowManager") as WindowManager
	assert_not_null(wm, "MainController must attach WindowManager child")
	var top_bar := root.get_node_or_null("UI/FloatingHUD/TopBar") as Control
	assert_not_null(top_bar, "UI/FloatingHUD/TopBar must exist")

	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	root.notification(Node.NOTIFICATION_WM_MOUSE_ENTER)
	assert_true(wm.hud_visible, "Hovering in COMPANION_BAR must set WindowManager.hud_visible = true")
	assert_true(top_bar.visible, "Hovering in COMPANION_BAR must show TopBar")

	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	assert_true(wm.hud_visible, "FULL_WINDOW must keep WindowManager.hud_visible = true")
	assert_true(top_bar.visible, "FULL_WINDOW must keep TopBar visible")

	root.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	assert_true(wm.hud_visible, "Mouse exit in FULL_WINDOW keeps hud_visible = true")

	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	assert_false(wm.hud_visible, "Returning to COMPANION_BAR after mouse exit in FULL_WINDOW must reset hud_visible = false")
	assert_false(top_bar.visible, "Returning to COMPANION_BAR after mouse exit in FULL_WINDOW must hide TopBar")


func test_edge_cat_hover_keeps_topbar_hidden_and_left_click_restores_companion_bar() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed)
	if packed == null:
		return

	var root := packed.instantiate()
	root.save_file_path = _tmp_dir.path_join("save.json")
	add_child_autofree(root)

	var wm := root.get_node_or_null("WindowManager") as WindowManager
	var top_bar := root.get_node_or_null("UI/FloatingHUD/TopBar") as Control
	assert_not_null(wm)
	assert_not_null(top_bar)

	wm.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT)
	root.notification(Node.NOTIFICATION_WM_MOUSE_ENTER)
	assert_false(wm.hud_visible, "Hovering in EDGE_CAT must keep WindowManager.hud_visible = false")
	assert_false(top_bar.visible, "Hovering in EDGE_CAT must keep TopBar hidden")

	root.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	assert_false(wm.hud_visible)
	assert_false(top_bar.visible)

	# Non-left mouse click should NOT restore COMPANION_BAR
	var right_click := InputEventMouseButton.new()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	root._gui_input(right_click)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.EDGE_CAT)

	# Left mouse button press in EDGE_CAT restores COMPANION_BAR
	var left_click := InputEventMouseButton.new()
	left_click.button_index = MOUSE_BUTTON_LEFT
	left_click.pressed = true
	root._gui_input(left_click)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.COMPANION_BAR, "Left-click in EDGE_CAT must restore COMPANION_BAR")
	assert_true(root.get_viewport().is_input_handled(), "Left-click restore must accept the input event")


func test_startup_save_recovery_toast_uses_saved_locale_before_translating() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed)
	if packed == null:
		return

	var save_path := _tmp_dir.path_join("save.json")
	var bak_state := SaveSchema.create_default()
	bak_state["window_prefs"]["locale"] = "en"
	bak_state["window_prefs"]["power_save"] = true
	bak_state["window_prefs"]["fps_cap_mode"] = "60"
	var bak_file := FileAccess.open(save_path + ".bak", FileAccess.WRITE)
	bak_file.store_string(JSON.stringify(bak_state, "\t"))
	bak_file.close()

	# Corrupt primary save so SaveManager emits save_recovered_from_backup during load_save()
	var primary_file := FileAccess.open(save_path, FileAccess.WRITE)
	primary_file.store_string("{ invalid json")
	primary_file.close()

	# Set a different locale prior to instantiation to prove saved locale ("en") is applied before tr()
	TranslationServer.set_locale("ja")

	var root := packed.instantiate()
	root.save_file_path = save_path
	add_child_autofree(root)

	assert_eq(TranslationServer.get_locale(), "en", "Saved locale from backup must be applied")
	var toast := root.get_node_or_null("UI/FloatingHUD/ToastLabel") as Label
	assert_not_null(toast)
	assert_true(toast.visible, "Recovery toast must be shown on startup")
	assert_eq(toast.text, "Primary save was corrupted and restored from backup.")

	# Also confirm _ready() initialization order preserved saved power_save & fps_cap_mode
	assert_true(root._fps_governor.power_save)
	assert_eq(root._fps_governor.fps_cap_mode, "60")
	assert_true(root._save_manager.data["window_prefs"]["power_save"])
	assert_eq(root._save_manager.data["window_prefs"]["fps_cap_mode"], "60")


func test_mode_and_always_on_top_immediately_sync_to_save_manager_window_prefs() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	assert_not_null(packed)
	if packed == null:
		return

	var root := packed.instantiate()
	root.save_file_path = _tmp_dir.path_join("save.json")
	add_child_autofree(root)

	var wm := root.get_node_or_null("WindowManager") as WindowManager
	var sm := root.get_node_or_null("SaveManager") as SaveManager
	assert_not_null(wm)
	assert_not_null(sm)

	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	assert_eq(sm.data["window_prefs"]["mode"], "full_window")

	wm.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT)
	assert_eq(sm.data["window_prefs"]["mode"], "edge_cat")

	wm.set_always_on_top(false)
	assert_false(sm.data["window_prefs"]["always_on_top"])

	root.set_power_save_enabled(true)
	assert_true(sm.data["window_prefs"]["power_save"])


func test_mouse_notification_before_ready_is_applied_after_startup() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate() as MainController
	main.save_file_path = _tmp_dir.path_join("save.json")
	main.notification(NOTIFICATION_WM_MOUSE_ENTER)
	add_child_autofree(main)
	assert_true(main.get_node("UI/FloatingHUD/TopBar").visible)
	main.notification(NOTIFICATION_WM_MOUSE_EXIT)
	assert_false(main.get_node("UI/FloatingHUD/TopBar").visible)


func test_rain_slider_and_shader_restore_saved_intensity() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate() as MainController
	main.save_file_path = _tmp_dir.path_join("save.json")
	add_child_autofree(main)
	var slider := main.get_node("UI/FloatingHUD/TopBar/RainSlider") as HSlider
	assert_almost_eq(slider.value, 0.75, 0.001)
	slider.value = 0.20
	assert_true(main._save_manager.save_atomic())

	var restored := scene.instantiate() as MainController
	restored.save_file_path = main.save_file_path
	add_child_autofree(restored)
	var restored_slider := restored.get_node("UI/FloatingHUD/TopBar/RainSlider") as HSlider
	var mat := restored.get_node("GlassFX/RainGlassRect").material as ShaderMaterial
	assert_almost_eq(restored_slider.value, 0.20, 0.001)
	assert_almost_eq(float(mat.get_shader_parameter("rain_intensity")), 0.20, 0.001)


func _press_hud_key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shift
	event.pressed = true
	get_viewport().push_input(event, true)
	event.pressed = false
	get_viewport().push_input(event, true)


func test_keyboard_focus_opens_companion_controls_and_releases_on_cancel_or_blur() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate() as MainController
	main.save_file_path = _tmp_dir.path_join("save.json")
	add_child_autofree(main)
	main.notification(NOTIFICATION_WM_MOUSE_EXIT)
	var bar := main.get_node("UI/FloatingHUD/TopBar") as Control
	var wm := main.get_node("WindowManager") as WindowManager
	assert_false(bar.visible)
	_press_hud_key(KEY_TAB)
	assert_true(bar.visible and wm.hud_visible)
	assert_true(bar.get_node("BtnBar").has_focus())
	_press_hud_key(KEY_TAB)
	assert_true(bar.get_node("BtnFull").has_focus())
	_press_hud_key(KEY_ESCAPE)
	assert_false(bar.visible or wm.hud_visible)
	assert_null(get_viewport().gui_get_focus_owner())

	_press_hud_key(KEY_TAB, true)
	assert_true(bar.get_node("RainSlider").has_focus())
	main.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_false(bar.visible or wm.hud_visible)
	assert_null(get_viewport().gui_get_focus_owner())


func test_keyboard_navigation_respects_window_modes_and_returns_from_edge_cat() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate() as MainController
	main.save_file_path = _tmp_dir.path_join("save.json")
	add_child_autofree(main)
	main.notification(NOTIFICATION_WM_MOUSE_EXIT)
	var bar := main.get_node("UI/FloatingHUD/TopBar") as Control
	var wm := main.get_node("WindowManager") as WindowManager
	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	_press_hud_key(KEY_TAB, true)
	assert_true(bar.get_node("RainSlider").has_focus())
	_press_hud_key(KEY_ESCAPE)
	assert_true(bar.visible and wm.hud_visible)

	wm.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT)
	_press_hud_key(KEY_TAB)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.EDGE_CAT)
	assert_false(bar.visible or wm.hud_visible)
	_press_hud_key(KEY_ENTER)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.COMPANION_BAR)
	assert_true(bar.get_node("BtnBar").has_focus())
	assert_eq(main._save_manager.data["window_prefs"]["mode"], "companion_bar")

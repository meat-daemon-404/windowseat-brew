extends GutTest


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

	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	var full_uv := rain_mat.get_shader_parameter("bay_uv_rect") as Vector4
	assert_almost_eq(full_uv.x, 0.08, 0.001)
	assert_almost_eq(full_uv.y, 0.08, 0.001)
	assert_almost_eq(full_uv.z, 0.84, 0.001)
	assert_almost_eq(full_uv.w, 0.64, 0.001)
	assert_true(rain_rect.visible)
	assert_true(glow_rect.visible)

	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	var bar_uv := rain_mat.get_shader_parameter("bay_uv_rect") as Vector4
	assert_almost_eq(bar_uv.x, 0.18, 0.001)
	assert_almost_eq(bar_uv.y, 0.16, 0.001)
	assert_almost_eq(bar_uv.z, 0.64, 0.001)
	assert_almost_eq(bar_uv.w, 0.64, 0.001)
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

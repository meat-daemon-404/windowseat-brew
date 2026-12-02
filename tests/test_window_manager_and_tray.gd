extends GutTest


func test_window_manager_recalculates_passthrough_only_on_dirty_changes() -> void:
	var wm := WindowManager.new()
	wm.headless_safe_mode = true
	add_child_autofree(wm)
	wm.apply_preferences({
		"mode": "companion_bar",
		"width_ratio": 0.78,
		"height_ratio": 0.20,
		"always_on_top": true,
	})
	var initial_count := wm.passthrough_recalc_count
	assert_eq(initial_count, 1, "Initial apply_preferences calculates passthrough once")

	# Setting same mode and same HUD state must NOT reallocate/recalculate
	wm.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	wm.set_hud_visible(false)
	assert_eq(wm.passthrough_recalc_count, initial_count, "No redundant passthrough recalculations")

	# Opening HUD triggers exactly one recalculation
	wm.set_hud_visible(true)
	assert_eq(wm.passthrough_recalc_count, initial_count + 1)

	# Switching to FULL_WINDOW triggers exactly one recalculation and clears passthrough
	wm.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
	assert_eq(wm.passthrough_recalc_count, initial_count + 2)
	assert_true(wm.last_passthrough_polygon.is_empty(), "FULL_WINDOW disables passthrough")


func test_tray_bridge_routes_actions_to_window_manager_and_quit_callback() -> void:
	var wm := WindowManager.new()
	wm.headless_safe_mode = true
	add_child_autofree(wm)

	var quit_called := [false]
	var tray := TrayBridge.new()
	add_child_autofree(tray)
	tray.bind(wm, func() -> void: quit_called[0] = true)

	tray.trigger_action(TrayBridge.TrayAction.EXPAND_FULL)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.FULL_WINDOW)

	tray.trigger_action(TrayBridge.TrayAction.EDGE_CAT)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.EDGE_CAT)

	tray.trigger_action(TrayBridge.TrayAction.DOCK_BAR)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.COMPANION_BAR)

	var prev_top := wm.always_on_top
	tray.trigger_action(TrayBridge.TrayAction.TOGGLE_ON_TOP)
	assert_eq(wm.always_on_top, not prev_top)

	tray.trigger_action(TrayBridge.TrayAction.RESET_POSITION)
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.COMPANION_BAR)

	tray.trigger_action(TrayBridge.TrayAction.QUIT)
	assert_true(quit_called[0], "QUIT action must invoke flush-and-quit callback")


func test_reset_to_safe_position_clamps_full_width_and_exports_preferences() -> void:
	var wm := WindowManager.new()
	wm.headless_safe_mode = true
	add_child_autofree(wm)
	wm.apply_preferences({
		"mode": "edge_cat",
		"width_ratio": 1.0,
		"height_ratio": 0.20,
		"always_on_top": false,
	})

	wm.reset_to_safe_position()
	assert_eq(wm.current_mode, WindowLayoutMath.WindowMode.COMPANION_BAR)
	assert_gte(wm.last_applied_rect.position.x, 0)
	assert_lte(wm.last_applied_rect.end.x, 1920, "Full-width bar must not overhang usable.end.x")
	assert_eq(wm.last_applied_rect.end.y, 1032)

	var exported := wm.export_preferences()
	assert_eq(exported["mode"], "companion_bar")
	assert_almost_eq(float(exported["width_ratio"]), 1.0, 0.001)
	assert_almost_eq(float(exported["height_ratio"]), 0.20, 0.001)
	assert_eq(exported["always_on_top"], false)

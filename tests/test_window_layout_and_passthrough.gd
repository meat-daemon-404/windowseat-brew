extends GutTest


func test_companion_bar_docks_to_usable_rect_bottom_respecting_ratios() -> void:
	# 1080p screen with 48px bottom taskbar -> usable height = 1032
	var usable := Rect2i(0, 0, 1920, 1032)
	var rect := WindowLayoutMath.compute_target_rect(
		WindowLayoutMath.WindowMode.COMPANION_BAR,
		usable,
		96,
		0.80,
		0.20
	)
	assert_eq(rect.size.x, int(round(1920 * 0.80)))
	assert_eq(rect.size.y, int(round(1032 * 0.20)))
	assert_eq(rect.end.y, usable.end.y, "Companion bar bottom must sit flush on usable_rect.end.y")
	assert_eq(rect.position.x, int((1920 - rect.size.x) / 2))


func test_companion_bar_respects_left_and_top_taskbar_offsets() -> void:
	# Left taskbar (80px) and top taskbar (40px)
	var usable := Rect2i(80, 40, 1840, 1040)
	var rect := WindowLayoutMath.compute_target_rect(
		WindowLayoutMath.WindowMode.COMPANION_BAR,
		usable,
		96,
		0.50, # below 0.60 -> clamped to 0.60
		0.30  # above 0.22 -> clamped to 0.22
	)
	assert_eq(rect.size.x, int(round(1840 * 0.60)))
	assert_eq(rect.size.y, int(round(1040 * 0.22)))
	assert_eq(rect.end.y, usable.end.y)
	assert_gte(rect.position.x, usable.position.x)


func test_full_window_scales_with_dpi_and_fits_inside_usable_rect() -> void:
	# 4K @ 150% DPI (144 dpi) -> 1280x720 * 1.5 = 1920x1080
	var usable_4k := Rect2i(0, 0, 3840, 2088)
	var r_4k := WindowLayoutMath.compute_target_rect(WindowLayoutMath.WindowMode.FULL_WINDOW, usable_4k, 144)
	assert_eq(r_4k.size, Vector2i(1920, 1080))

	# Small 1080p @ 150% DPI -> must clamp inside usable_rect while keeping 16:9
	var usable_1080 := Rect2i(0, 0, 1920, 1008)
	var r_small := WindowLayoutMath.compute_target_rect(WindowLayoutMath.WindowMode.FULL_WINDOW, usable_1080, 144)
	assert_lte(r_small.size.x, usable_1080.size.x)
	assert_lte(r_small.size.y, usable_1080.size.y)
	var aspect := float(r_small.size.x) / float(r_small.size.y)
	assert_almost_eq(aspect, 16.0 / 9.0, 0.02)


func test_edge_cat_docks_to_bottom_right_corner_scaled_by_dpi() -> void:
	var usable := Rect2i(0, 0, 1920, 1032)
	var rect := WindowLayoutMath.compute_target_rect(WindowLayoutMath.WindowMode.EDGE_CAT, usable, 144)
	assert_eq(rect.size, Vector2i(240, 180)) # 160x120 * 1.5
	assert_eq(rect.end.x, usable.end.x - 18) # 12 * 1.5 margin
	assert_eq(rect.end.y, usable.end.y)


func test_out_of_bounds_window_snaps_back_to_primary_bottom_left() -> void:
	var primary := Rect2i(0, 0, 1920, 1032)
	var screens: Array[Rect2i] = [primary]
	# Window left behind on unplugged right monitor at x = 2500
	var orphaned := Rect2i(2500, 300, 800, 200)
	var recovered := WindowLayoutMath.recover_if_out_of_bounds(orphaned, screens, primary)
	assert_eq(recovered.position.x, primary.position.x + 16)
	assert_eq(recovered.end.y, primary.end.y)


func test_out_of_bounds_full_width_recovery_stays_inside_primary_bounds() -> void:
	var primary := Rect2i(80, 40, 1840, 1040)
	var screens: Array[Rect2i] = [primary]

	# Full-width (width_ratio = 1.0) or wider-monitor window orphaned off-screen
	var full_width_orphaned := Rect2i(2500, 300, 1840, 200)
	var recovered_exact := WindowLayoutMath.recover_if_out_of_bounds(full_width_orphaned, screens, primary)
	assert_gte(recovered_exact.position.x, primary.position.x)
	assert_lte(recovered_exact.end.x, primary.end.x)
	assert_eq(recovered_exact.size.x, primary.size.x)
	assert_eq(recovered_exact.end.y, primary.end.y)

	var wider_orphaned := Rect2i(2500, 300, 2560, 220)
	var recovered_wider := WindowLayoutMath.recover_if_out_of_bounds(wider_orphaned, screens, primary)
	assert_gte(recovered_wider.position.x, primary.position.x)
	assert_lte(recovered_wider.end.x, primary.end.x)
	assert_eq(recovered_wider.size.x, primary.size.x)
	assert_eq(recovered_wider.end.y, primary.end.y)


func test_passthrough_polygons_valid_for_all_three_modes() -> void:
	var bar_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.COMPANION_BAR, Vector2i(1500, 210), false)
	assert_true(PassthroughGeometry.is_valid_polygon(bar_poly, Vector2i(1500, 210), false))
	assert_gt(absf(PassthroughGeometry.signed_area(bar_poly)), 1000.0)

	var bar_hud_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.COMPANION_BAR, Vector2i(1500, 210), true)
	assert_true(PassthroughGeometry.is_valid_polygon(bar_hud_poly, Vector2i(1500, 210), false))
	assert_gt(absf(PassthroughGeometry.signed_area(bar_hud_poly)), absf(PassthroughGeometry.signed_area(bar_poly)))

	var full_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.FULL_WINDOW, Vector2i(1280, 720), true)
	assert_true(PassthroughGeometry.is_valid_polygon(full_poly, Vector2i(1280, 720), true))

	var cat_poly := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.EDGE_CAT, Vector2i(160, 120), false)
	assert_true(PassthroughGeometry.is_valid_polygon(cat_poly, Vector2i(160, 120), false))


func test_companion_bar_hud_passthrough_top_bay_stays_above_topbar_on_1080p_and_4k() -> void:
	# 1080p @ 100% DPI (96 dpi): companion bar ~ 1498x206, TopBar offset_top = 8.0 physical px
	var rect_1080 := WindowLayoutMath.compute_target_rect(
		WindowLayoutMath.WindowMode.COMPANION_BAR,
		Rect2i(0, 0, 1920, 1032),
		96
	)
	var poly_1080 := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.COMPANION_BAR, rect_1080.size, true)
	assert_true(PassthroughGeometry.is_valid_polygon(poly_1080, rect_1080.size, false))
	assert_lte(poly_1080[3].y, 4.0, "1080p HUD top_bay_y must stay <= 4.0 px")
	assert_lte(poly_1080[4].y, 4.0, "1080p HUD top_bay_y right vertex must stay <= 4.0 px")
	assert_lt(poly_1080[3].y, 8.0 * WindowLayoutMath.compute_dpi_scale(96), "TopBar offset_top=8 must sit inside clickable bay")

	# 4K @ 200% DPI (192 dpi): companion bar ~ 2995x418, TopBar offset_top = 8.0 * 2.0 = 16.0 physical px
	var rect_4k := WindowLayoutMath.compute_target_rect(
		WindowLayoutMath.WindowMode.COMPANION_BAR,
		Rect2i(0, 0, 3840, 2088),
		192
	)
	var poly_4k := PassthroughGeometry.build_polygon(WindowLayoutMath.WindowMode.COMPANION_BAR, rect_4k.size, true)
	assert_true(PassthroughGeometry.is_valid_polygon(poly_4k, rect_4k.size, false))
	assert_lte(poly_4k[3].y, 4.0, "4K HUD top_bay_y must stay <= 4.0 px")
	assert_lte(poly_4k[4].y, 4.0, "4K HUD top_bay_y right vertex must stay <= 4.0 px")
	assert_lt(poly_4k[3].y, 8.0 * WindowLayoutMath.compute_dpi_scale(192), "4K TopBar offset_top must sit inside clickable bay")

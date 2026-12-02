class_name WindowLayoutMath
extends RefCounted

enum WindowMode {
	COMPANION_BAR,
	FULL_WINDOW,
	EDGE_CAT,
}

const MIN_BAR_WIDTH_RATIO: float = 0.60
const MAX_BAR_WIDTH_RATIO: float = 1.00
const MIN_BAR_HEIGHT_RATIO: float = 0.16
const MAX_BAR_HEIGHT_RATIO: float = 0.22

const FULL_BASE_WIDTH: int = 1280
const FULL_BASE_HEIGHT: int = 720
const EDGE_CAT_BASE_WIDTH: int = 160
const EDGE_CAT_BASE_HEIGHT: int = 120
const EDGE_CAT_BASE_MARGIN_X: int = 12
const SAFE_RECOVERY_MARGIN_X: int = 16
const MIN_VISIBLE_OVERLAP_PX: int = 64


static func mode_from_string(mode_name: String) -> WindowMode:
	match mode_name:
		"full_window":
			return WindowMode.FULL_WINDOW
		"edge_cat":
			return WindowMode.EDGE_CAT
		_:
			return WindowMode.COMPANION_BAR


static func mode_to_string(mode: WindowMode) -> String:
	match mode:
		WindowMode.FULL_WINDOW:
			return "full_window"
		WindowMode.EDGE_CAT:
			return "edge_cat"
		_:
			return "companion_bar"


static func compute_dpi_scale(dpi: int) -> float:
	if dpi <= 0:
		return 1.0
	return clampf(float(dpi) / 96.0, 1.0, 2.0)


static func compute_target_rect(
	mode: WindowMode,
	usable_rect: Rect2i,
	dpi: int,
	width_ratio: float = 0.78,
	height_ratio: float = 0.20
) -> Rect2i:
	var scale := compute_dpi_scale(dpi)
	match mode:
		WindowMode.COMPANION_BAR:
			var wr := clampf(width_ratio, MIN_BAR_WIDTH_RATIO, MAX_BAR_WIDTH_RATIO)
			var hr := clampf(height_ratio, MIN_BAR_HEIGHT_RATIO, MAX_BAR_HEIGHT_RATIO)
			var w := maxi(320, int(round(float(usable_rect.size.x) * wr)))
			var h := maxi(120, int(round(float(usable_rect.size.y) * hr)))
			var x := usable_rect.position.x + int((usable_rect.size.x - w) / 2)
			var y := usable_rect.end.y - h
			return Rect2i(x, y, w, h)

		WindowMode.FULL_WINDOW:
			var max_w := maxi(320, usable_rect.size.x - int(round(32.0 * scale)))
			var max_h := maxi(180, usable_rect.size.y - int(round(32.0 * scale)))
			var target_w := int(round(float(FULL_BASE_WIDTH) * scale))
			var target_h := int(round(float(FULL_BASE_HEIGHT) * scale))
			var fit_scale := minf(1.0, minf(float(max_w) / float(target_w), float(max_h) / float(target_h)))
			var w := int(round(float(target_w) * fit_scale))
			var h := int(round(float(target_h) * fit_scale))
			var x := usable_rect.position.x + int((usable_rect.size.x - w) / 2)
			var y := usable_rect.position.y + int((usable_rect.size.y - h) / 2)
			return Rect2i(x, y, w, h)

		WindowMode.EDGE_CAT:
			var w := int(round(float(EDGE_CAT_BASE_WIDTH) * scale))
			var h := int(round(float(EDGE_CAT_BASE_HEIGHT) * scale))
			var margin_x := int(round(float(EDGE_CAT_BASE_MARGIN_X) * scale))
			var x := usable_rect.end.x - w - margin_x
			var y := usable_rect.end.y - h
			return Rect2i(x, y, w, h)

	return usable_rect


static func recover_if_out_of_bounds(
	current_rect: Rect2i,
	all_usable_rects: Array[Rect2i],
	primary_usable: Rect2i
) -> Rect2i:
	for screen_rect in all_usable_rects:
		var overlap := current_rect.intersection(screen_rect)
		if overlap.size.x >= MIN_VISIBLE_OVERLAP_PX and overlap.size.y >= MIN_VISIBLE_OVERLAP_PX:
			return current_rect

	var w := mini(current_rect.size.x, primary_usable.size.x)
	var h := mini(current_rect.size.y, primary_usable.size.y)
	var safe_x := maxi(
		primary_usable.position.x,
		mini(primary_usable.position.x + SAFE_RECOVERY_MARGIN_X, primary_usable.end.x - w)
	)
	var safe_y := primary_usable.end.y - h
	return Rect2i(safe_x, safe_y, w, h)

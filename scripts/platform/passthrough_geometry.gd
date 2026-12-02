class_name PassthroughGeometry
extends RefCounted


## Builds the clickable (NON-passthrough) polygon in window-local coordinates.
## Returning an empty PackedVector2Array disables passthrough (full window clickable).
static func build_polygon(
	mode: WindowLayoutMath.WindowMode,
	window_size: Vector2i,
	hud_visible: bool = false
) -> PackedVector2Array:
	if mode == WindowLayoutMath.WindowMode.FULL_WINDOW:
		return PackedVector2Array()

	var w := float(maxi(1, window_size.x))
	var h := float(maxi(1, window_size.y))

	if mode == WindowLayoutMath.WindowMode.EDGE_CAT:
		# Rounded cat sleeping silhouette centered toward bottom of 160x120 logical box
		return _clamp_polygon(PackedVector2Array([
			Vector2(w * 0.16, h * 0.98),
			Vector2(w * 0.12, h * 0.56),
			Vector2(w * 0.24, h * 0.24),
			Vector2(w * 0.36, h * 0.12),
			Vector2(w * 0.48, h * 0.24),
			Vector2(w * 0.72, h * 0.28),
			Vector2(w * 0.88, h * 0.52),
			Vector2(w * 0.86, h * 0.98),
		]), window_size)

	# COMPANION_BAR: cafe sill + arched window bay; top corners remain transparent & click-through
	var top_bay_y := minf(h * 0.01, 4.0) if hud_visible else h * 0.18
	var sill_y := h * 0.42
	return _clamp_polygon(PackedVector2Array([
		Vector2(w * 0.02, h),
		Vector2(w * 0.02, sill_y),
		Vector2(w * 0.14, sill_y),
		Vector2(w * 0.18, top_bay_y),
		Vector2(w * 0.82, top_bay_y),
		Vector2(w * 0.86, sill_y),
		Vector2(w * 0.98, sill_y),
		Vector2(w * 0.98, h),
	]), window_size)


static func is_valid_polygon(
	poly: PackedVector2Array,
	window_size: Vector2i,
	expect_empty: bool = false
) -> bool:
	if expect_empty:
		return poly.is_empty()
	if poly.size() < 3:
		return false
	for p in poly:
		if is_nan(p.x) or is_nan(p.y) or is_inf(p.x) or is_inf(p.y):
			return false
		if p.x < 0.0 or p.y < 0.0 or p.x > float(window_size.x) or p.y > float(window_size.y):
			return false
	return absf(signed_area(poly)) > 1.0


static func signed_area(poly: PackedVector2Array) -> float:
	if poly.size() < 3:
		return 0.0
	var area := 0.0
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		area += (a.x * b.y) - (b.x * a.y)
	return area * 0.5


static func _clamp_polygon(poly: PackedVector2Array, window_size: Vector2i) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(poly.size())
	var max_x := float(maxi(1, window_size.x))
	var max_y := float(maxi(1, window_size.y))
	for i in range(poly.size()):
		out[i] = Vector2(clampf(poly[i].x, 0.0, max_x), clampf(poly[i].y, 0.0, max_y))
	return out

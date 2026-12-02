class_name PrototypeArt
extends Control

## Procedural warm storybook cafe prototype renderer so M1 looks publishable
## in 15-second Xiaohongshu/Bilibili/Twitter clips before external PNGs arrive.

@export_enum("backdrop", "interior", "cats_and_props") var layer_role: String = "backdrop"

var window_mode: WindowLayoutMath.WindowMode = WindowLayoutMath.WindowMode.COMPANION_BAR
var _anim_time: float = 0.0


func set_window_mode(mode: WindowLayoutMath.WindowMode) -> void:
	window_mode = mode
	queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta
	if layer_role == "cats_and_props":
		queue_redraw()


func _draw() -> void:
	var s := size
	if s.x <= 4.0 or s.y <= 4.0:
		return

	if window_mode == WindowLayoutMath.WindowMode.EDGE_CAT:
		if layer_role == "cats_and_props":
			_draw_sleeping_cat(Vector2(s.x * 0.50, s.y * 0.72), minf(s.x, s.y) * 0.36)
		return

	var bay_rect := _get_window_bay_rect(s)
	match layer_role:
		"backdrop":
			_draw_city_backdrop(bay_rect)
		"interior":
			_draw_wooden_window_and_sill(s, bay_rect)
		"cats_and_props":
			_draw_sill_props_and_cat(s, bay_rect)


func _get_window_bay_rect(s: Vector2) -> Rect2:
	if window_mode == WindowLayoutMath.WindowMode.FULL_WINDOW:
		return Rect2(s.x * 0.08, s.y * 0.08, s.x * 0.84, s.y * 0.64)
	# COMPANION_BAR: central bay leaves top-left & top-right corners transparent
	return Rect2(s.x * 0.18, s.y * 0.16, s.x * 0.64, s.y * 0.64)


func _draw_city_backdrop(bay: Rect2) -> void:
	# Deep twilight old-town sky
	draw_rect(bay, Color(0.10, 0.13, 0.22, 0.96), true)
	draw_rect(Rect2(bay.position.x, bay.position.y + bay.size.y * 0.45, bay.size.x, bay.size.y * 0.55), Color(0.17, 0.16, 0.26, 0.88), true)

	# Distant warm horizon glow
	draw_rect(Rect2(bay.position.x, bay.end.y - bay.size.y * 0.22, bay.size.x, bay.size.y * 0.22), Color(0.42, 0.26, 0.24, 0.45), true)

	# Layered old-town silhouettes
	var bldg_count := 10
	var bw := bay.size.x / float(bldg_count)
	var heights: Array[float] = [0.46, 0.62, 0.38, 0.70, 0.52, 0.44, 0.66, 0.48, 0.58, 0.40]
	for i in range(bldg_count):
		var bh := bay.size.y * heights[i]
		var bx := bay.position.x + float(i) * bw
		var by := bay.end.y - bh
		draw_rect(Rect2(bx, by, bw + 1.0, bh), Color(0.08, 0.09, 0.15, 0.95), true)

		# Warm bokeh apartment windows
		for wy in range(3):
			var y_pos := by + 12.0 + float(wy) * 16.0
			if y_pos + 6.0 >= bay.end.y - 8.0:
				continue
			if (i + wy) % 2 == 0:
				draw_rect(Rect2(bx + bw * 0.25, y_pos, bw * 0.18, 6.0), Color(0.98, 0.78, 0.42, 0.72), true)
			if (i * 3 + wy) % 3 == 0:
				draw_rect(Rect2(bx + bw * 0.58, y_pos, bw * 0.16, 6.0), Color(0.95, 0.64, 0.36, 0.55), true)


func _draw_wooden_window_and_sill(s: Vector2, bay: Rect2) -> void:
	var frame_wood := Color(0.24, 0.15, 0.11, 1.0)
	var sill_top := Color(0.38, 0.24, 0.16, 1.0)
	var sill_front := Color(0.20, 0.12, 0.09, 1.0)
	var border := 10.0

	# Window outer wooden frame around bay
	draw_rect(Rect2(bay.position.x - border, bay.position.y - border, bay.size.x + border * 2.0, border), frame_wood, true)
	draw_rect(Rect2(bay.position.x - border, bay.position.y, border, bay.size.y), frame_wood, true)
	draw_rect(Rect2(bay.end.x, bay.position.y, border, bay.size.y), frame_wood, true)
	# Center mullions
	draw_rect(Rect2(bay.position.x + bay.size.x * 0.33, bay.position.y, 4.0, bay.size.y), frame_wood, true)
	draw_rect(Rect2(bay.position.x + bay.size.x * 0.66, bay.position.y, 4.0, bay.size.y), frame_wood, true)

	# Cafe windowsill / counter bar spanning lower body
	var sill_x := s.x * 0.02
	var sill_w := s.x * 0.96
	var sill_y := bay.end.y - 4.0
	draw_rect(Rect2(sill_x, sill_y, sill_w, 16.0), sill_top, true)
	draw_rect(Rect2(sill_x, sill_y + 16.0, sill_w, maxf(12.0, s.y - sill_y - 16.0)), sill_front, true)

	# Hanging pendant lamp shade at top center
	var lamp_x := bay.position.x + bay.size.x * 0.5
	var lamp_y := bay.position.y + 22.0
	draw_line(Vector2(lamp_x, bay.position.y - border), Vector2(lamp_x, lamp_y), Color(0.14, 0.10, 0.08, 1.0), 2.5)
	draw_colored_polygon(PackedVector2Array([
		Vector2(lamp_x - 24.0, lamp_y + 16.0),
		Vector2(lamp_x - 10.0, lamp_y),
		Vector2(lamp_x + 10.0, lamp_y),
		Vector2(lamp_x + 24.0, lamp_y + 16.0),
	]), Color(0.32, 0.21, 0.14, 1.0))
	draw_circle(Vector2(lamp_x, lamp_y + 16.0), 6.0, Color(1.0, 0.88, 0.62, 1.0))


func _draw_sill_props_and_cat(s: Vector2, bay: Rect2) -> void:
	var sill_y := bay.end.y + 2.0

	# Steaming pour-over ceramic mug on left windowsill
	var mug_pos := Vector2(bay.position.x + bay.size.x * 0.20, sill_y)
	draw_rect(Rect2(mug_pos.x - 12.0, mug_pos.y - 22.0, 24.0, 22.0), Color(0.92, 0.86, 0.78, 1.0), true)
	draw_arc(Vector2(mug_pos.x + 12.0, mug_pos.y - 11.0), 6.0, -PI * 0.5, PI * 0.5, 10, Color(0.92, 0.86, 0.78, 1.0), 3.0)
	# Animated steam wisps
	for i in range(2):
		var phase := _anim_time * 1.6 + float(i) * 1.8
		var sx := mug_pos.x - 4.0 + float(i) * 8.0 + sin(phase) * 3.0
		var sy := mug_pos.y - 28.0 - fmod(phase * 6.0, 18.0)
		draw_circle(Vector2(sx, sy), 3.5, Color(1.0, 0.96, 0.90, 0.35))

	# Small potted ivy on right windowsill
	var pot_pos := Vector2(bay.position.x + bay.size.x * 0.82, sill_y)
	draw_rect(Rect2(pot_pos.x - 14.0, pot_pos.y - 20.0, 28.0, 20.0), Color(0.68, 0.36, 0.24, 1.0), true)
	draw_circle(Vector2(pot_pos.x - 8.0, pot_pos.y - 26.0), 9.0, Color(0.24, 0.48, 0.30, 1.0))
	draw_circle(Vector2(pot_pos.x + 7.0, pot_pos.y - 28.0), 10.0, Color(0.30, 0.56, 0.34, 1.0))
	draw_circle(Vector2(pot_pos.x, pot_pos.y - 34.0), 8.0, Color(0.36, 0.62, 0.38, 1.0))

	# Sleeping orange tabby cat curled up near center-right
	var cat_pos := Vector2(bay.position.x + bay.size.x * 0.56, sill_y)
	var cat_scale := clampf(s.y * 0.14, 24.0, 44.0)
	_draw_sleeping_cat(cat_pos, cat_scale)


func _draw_sleeping_cat(anchor: Vector2, r: float) -> void:
	var fur := Color(0.92, 0.56, 0.26, 1.0)
	var stripe := Color(0.74, 0.38, 0.16, 1.0)
	var breathe := 1.0 + sin(_anim_time * 1.8) * 0.035

	# Curled body
	draw_circle(Vector2(anchor.x, anchor.y - r * 0.42 * breathe), r * 0.56, fur)
	draw_circle(Vector2(anchor.x + r * 0.38, anchor.y - r * 0.34 * breathe), r * 0.42, fur)
	# Head & triangular ears
	var head := Vector2(anchor.x - r * 0.42, anchor.y - r * 0.52)
	draw_circle(head, r * 0.34, fur)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-r * 0.28, -r * 0.14),
		head + Vector2(-r * 0.18, -r * 0.48),
		head + Vector2(-r * 0.02, -r * 0.24),
	]), fur)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(r * 0.02, -r * 0.24),
		head + Vector2(r * 0.18, -r * 0.48),
		head + Vector2(r * 0.28, -r * 0.14),
	]), fur)
	# Closed happy eyes
	draw_line(head + Vector2(-r * 0.16, 0.0), head + Vector2(-r * 0.05, 0.0), stripe, 2.0)
	draw_line(head + Vector2(r * 0.05, 0.0), head + Vector2(r * 0.16, 0.0), stripe, 2.0)
	# Gently swaying tail tip
	var tail_tip := Vector2(anchor.x + r * 0.85, anchor.y - r * 0.16 + sin(_anim_time * 2.2) * r * 0.10)
	draw_line(Vector2(anchor.x + r * 0.62, anchor.y - r * 0.12), tail_tip, stripe, 5.0)

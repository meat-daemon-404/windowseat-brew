class_name WindowManager
extends Node

signal mode_changed(mode: WindowLayoutMath.WindowMode)
signal always_on_top_changed(enabled: bool)
signal passthrough_updated(poly: PackedVector2Array)

var current_mode: WindowLayoutMath.WindowMode = WindowLayoutMath.WindowMode.COMPANION_BAR
var always_on_top: bool = true
var width_ratio: float = 0.78
var height_ratio: float = 0.20
var hud_visible: bool = false
var headless_safe_mode: bool = false

var passthrough_recalc_count: int = 0
var last_passthrough_polygon: PackedVector2Array = PackedVector2Array()
var last_applied_rect: Rect2i = Rect2i(0, 0, 1280, 720)
var last_content_scale_mode: int = Window.CONTENT_SCALE_MODE_DISABLED
var last_content_scale_factor: float = 1.0

var _initialized: bool = false
var _last_screen_signature: String = ""
var _screen_check_timer: Timer = null


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		headless_safe_mode = true

	var root_win := get_tree().root
	if root_win != null and not headless_safe_mode:
		root_win.transparent_bg = true
		root_win.size_changed.connect(_on_window_size_changed)

	# Lightweight 1Hz monitor for multi-monitor unplug / resolution / DPI changes (Spec §4)
	_screen_check_timer = Timer.new()
	_screen_check_timer.wait_time = 1.0
	_screen_check_timer.autostart = not headless_safe_mode
	_screen_check_timer.timeout.connect(_check_screen_topology)
	add_child(_screen_check_timer)


func apply_preferences(window_prefs: Dictionary) -> void:
	width_ratio = clampf(float(window_prefs.get("width_ratio", 0.78)), 0.60, 1.00)
	height_ratio = clampf(float(window_prefs.get("height_ratio", 0.20)), 0.16, 0.22)
	always_on_top = bool(window_prefs.get("always_on_top", true))
	current_mode = WindowLayoutMath.mode_from_string(str(window_prefs.get("mode", "companion_bar")))
	_initialized = true
	_apply_window_flags()
	_apply_geometry_and_passthrough()
	mode_changed.emit(current_mode)
	always_on_top_changed.emit(always_on_top)


func set_mode(mode: WindowLayoutMath.WindowMode) -> void:
	if _initialized and current_mode == mode:
		return
	current_mode = mode
	_initialized = true
	_apply_window_flags()
	_apply_geometry_and_passthrough()
	mode_changed.emit(current_mode)


func set_hud_visible(visible: bool) -> void:
	if hud_visible == visible:
		return
	hud_visible = visible
	_refresh_passthrough_only()


func set_always_on_top(enabled: bool) -> void:
	if always_on_top == enabled:
		return
	always_on_top = enabled
	_apply_window_flags()
	always_on_top_changed.emit(always_on_top)


func reset_to_safe_position() -> void:
	current_mode = WindowLayoutMath.WindowMode.COMPANION_BAR
	_initialized = true
	_apply_window_flags()
	var screen_idx := 0 if headless_safe_mode else DisplayServer.get_primary_screen()
	var usable := Rect2i(0, 0, 1920, 1032) if headless_safe_mode else DisplayServer.screen_get_usable_rect(screen_idx)
	var dpi := 96 if headless_safe_mode else DisplayServer.screen_get_dpi(screen_idx)
	_apply_content_scale(dpi)
	var target := WindowLayoutMath.compute_target_rect(current_mode, usable, dpi, width_ratio, height_ratio)
	target.position.x = maxi(
		usable.position.x,
		mini(usable.position.x + WindowLayoutMath.SAFE_RECOVERY_MARGIN_X, usable.end.x - target.size.x)
	)
	_commit_window_rect(target)
	_refresh_passthrough_only()
	mode_changed.emit(current_mode)


func export_preferences() -> Dictionary:
	return {
		"mode": WindowLayoutMath.mode_to_string(current_mode),
		"width_ratio": width_ratio,
		"height_ratio": height_ratio,
		"always_on_top": always_on_top,
	}


func _apply_window_flags() -> void:
	if headless_safe_mode:
		return
	var is_full := current_mode == WindowLayoutMath.WindowMode.FULL_WINDOW
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, not is_full)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, not is_full)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, always_on_top)
	var tree := get_tree()
	var root_win := tree.root if tree != null else null
	if root_win != null:
		root_win.transparent_bg = not is_full


func _apply_content_scale(dpi: int) -> void:
	var is_full := current_mode == WindowLayoutMath.WindowMode.FULL_WINDOW
	var scale_mode := Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if is_full else Window.CONTENT_SCALE_MODE_DISABLED
	var scale_factor := 1.0 if is_full else WindowLayoutMath.compute_dpi_scale(dpi)
	last_content_scale_mode = scale_mode
	last_content_scale_factor = scale_factor

	if headless_safe_mode:
		return
	var tree := get_tree()
	var root_win := tree.root if tree != null else null
	if root_win == null:
		return

	if is_full:
		root_win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root_win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root_win.content_scale_size = Vector2i(WindowLayoutMath.FULL_BASE_WIDTH, WindowLayoutMath.FULL_BASE_HEIGHT)
		root_win.content_scale_factor = 1.0
	else:
		root_win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root_win.content_scale_factor = scale_factor


func _apply_geometry_and_passthrough() -> void:
	var screen_idx := 0
	var usable := Rect2i(0, 0, 1920, 1032)
	var dpi := 96
	if not headless_safe_mode:
		screen_idx = DisplayServer.window_get_current_screen()
		if screen_idx < 0 or screen_idx >= DisplayServer.get_screen_count():
			screen_idx = DisplayServer.get_primary_screen()
		usable = DisplayServer.screen_get_usable_rect(screen_idx)
		dpi = DisplayServer.screen_get_dpi(screen_idx)

	_apply_content_scale(dpi)
	var target := WindowLayoutMath.compute_target_rect(current_mode, usable, dpi, width_ratio, height_ratio)
	_commit_window_rect(target)
	_refresh_passthrough_only()


func _commit_window_rect(rect: Rect2i) -> void:
	last_applied_rect = rect
	if headless_safe_mode:
		return
	DisplayServer.window_set_size(rect.size)
	DisplayServer.window_set_position(rect.position)


func _refresh_passthrough_only() -> void:
	var win_size := last_applied_rect.size
	if not headless_safe_mode:
		var live_size := DisplayServer.window_get_size()
		if live_size.x > 0 and live_size.y > 0:
			win_size = live_size
	last_passthrough_polygon = PassthroughGeometry.build_polygon(current_mode, win_size, hud_visible)
	passthrough_recalc_count += 1
	if not headless_safe_mode:
		DisplayServer.window_set_mouse_passthrough(last_passthrough_polygon)
	passthrough_updated.emit(last_passthrough_polygon)


func _on_window_size_changed() -> void:
	if _initialized:
		_refresh_passthrough_only()


func _check_screen_topology() -> void:
	if headless_safe_mode:
		return
	var count := DisplayServer.get_screen_count()
	var parts: PackedStringArray = []
	var all_usable: Array[Rect2i] = []
	for i in range(count):
		var r := DisplayServer.screen_get_usable_rect(i)
		all_usable.append(r)
		parts.append("%d:%s:%d" % [i, str(r), DisplayServer.screen_get_dpi(i)])
	var sig := "|".join(parts)
	if _last_screen_signature.is_empty():
		_last_screen_signature = sig
		return
	if sig == _last_screen_signature:
		return
	_last_screen_signature = sig

	var screen_idx := DisplayServer.window_get_current_screen()
	if screen_idx < 0 or screen_idx >= count:
		screen_idx = DisplayServer.get_primary_screen()
	_apply_content_scale(DisplayServer.screen_get_dpi(screen_idx))

	var primary_usable := DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	var current_rect := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var safe_rect := WindowLayoutMath.recover_if_out_of_bounds(current_rect, all_usable, primary_usable)
	if safe_rect != current_rect:
		_commit_window_rect(safe_rect)
		_refresh_passthrough_only()

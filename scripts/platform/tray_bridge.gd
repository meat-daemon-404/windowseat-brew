class_name TrayBridge
extends Node

signal action_requested(action_id: int)

enum TrayAction {
	EXPAND_FULL = 1,
	DOCK_BAR = 2,
	EDGE_CAT = 3,
	TOGGLE_ON_TOP = 4,
	RESET_POSITION = 5,
	QUIT = 6,
}

var _window_manager: WindowManager = null
var _on_quit: Callable = Callable()
var _popup: PopupMenu = null
var _indicator: StatusIndicator = null


func bind(window_manager: WindowManager, on_quit: Callable) -> void:
	if _window_manager != null and _window_manager.always_on_top_changed.is_connected(_on_always_on_top_changed):
		_window_manager.always_on_top_changed.disconnect(_on_always_on_top_changed)
	_window_manager = window_manager
	_on_quit = on_quit
	if _window_manager != null:
		_window_manager.always_on_top_changed.connect(_on_always_on_top_changed)
	if _indicator == null:
		_build_status_indicator()
	else:
		sync_labels()


func trigger_action(action_id: int) -> void:
	action_requested.emit(action_id)
	if action_id == TrayAction.QUIT:
		if _on_quit.is_valid():
			_on_quit.call()
		return
	if _window_manager == null:
		return
	match action_id:
		TrayAction.EXPAND_FULL:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW)
		TrayAction.DOCK_BAR:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
		TrayAction.EDGE_CAT:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT)
		TrayAction.TOGGLE_ON_TOP:
			_window_manager.set_always_on_top(not _window_manager.always_on_top)
		TrayAction.RESET_POSITION:
			_window_manager.reset_to_safe_position()


func sync_labels() -> void:
	if _popup == null:
		return
	_popup.clear()
	_popup.add_item(tr("TRAY_EXPAND_FULL"), TrayAction.EXPAND_FULL)
	_popup.add_item(tr("TRAY_DOCK_BAR"), TrayAction.DOCK_BAR)
	_popup.add_item(tr("TRAY_EDGE_CAT"), TrayAction.EDGE_CAT)
	_popup.add_separator()
	_popup.add_check_item(tr("TRAY_TOGGLE_ON_TOP"), TrayAction.TOGGLE_ON_TOP)
	if _window_manager != null:
		var idx := _popup.get_item_index(TrayAction.TOGGLE_ON_TOP)
		_popup.set_item_checked(idx, _window_manager.always_on_top)
	_popup.add_item(tr("TRAY_RESET_POSITION"), TrayAction.RESET_POSITION)
	_popup.add_separator()
	_popup.add_item(tr("TRAY_QUIT"), TrayAction.QUIT)


func _build_status_indicator() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return
	if not is_inside_tree():
		return

	_popup = PopupMenu.new()
	_popup.name = "TrayPopupMenu"
	_popup.id_pressed.connect(trigger_action)
	add_child(_popup)
	sync_labels()

	_indicator = StatusIndicator.new()
	_indicator.tooltip = tr("APP_TITLE")
	_indicator.icon = _make_tray_icon_texture()
	add_child(_indicator)
	_indicator.menu = _popup.get_path()


func _on_always_on_top_changed(enabled: bool) -> void:
	if _popup == null:
		return
	var idx := _popup.get_item_index(TrayAction.TOGGLE_ON_TOP)
	if idx >= 0:
		_popup.set_item_checked(idx, enabled)


func _make_tray_icon_texture() -> ImageTexture:
	# 16x16 warm amber coffee-cup fallback icon so tray works before final .ico art arrives
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cup := Color(0.95, 0.72, 0.42, 1.0)
	var rim := Color(1.0, 0.92, 0.78, 1.0)
	for y in range(6, 14):
		for x in range(3, 12):
			img.set_pixel(x, y, cup)
	for x in range(3, 12):
		img.set_pixel(x, 6, rim)
	# Handle
	for y in range(7, 12):
		img.set_pixel(12, y, cup)
		img.set_pixel(13, y, cup)
	return ImageTexture.create_from_image(img)

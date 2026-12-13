class_name MainController
extends Control

const TRANSLATIONS_CSV_PATH := "res://localization/translations.csv"

@onready var _backdrop_art: PrototypeArt = $CityBackdrop/BackdropArt
@onready var _rain_rect: ColorRect = $GlassFX/RainGlassRect
@onready var _interior_art: PrototypeArt = $Interior/InteriorArt
@onready var _props_art: PrototypeArt = $CatsAndProps/PropsArt
@onready var _lamp_glow_rect: ColorRect = $WarmLight/LampGlowRect
@onready var _hud_root: Control = $UI/FloatingHUD

var _registry: ContentRegistry = null
var _save_manager: SaveManager = null
var _window_manager: WindowManager = null
var _tray_bridge: TrayBridge = null
var _fps_governor: FrameRateGovernor = null

var _is_mouse_interacting: bool = false
var _keyboard_hud: bool = false
var _debug_visible: bool = false
var _previous_auto_quit: bool = true
var _quit_pending: bool = false
var _save_failed_dialog: ConfirmationDialog = null
var save_file_path: String = "user://save.json"


func _ready() -> void:
	# A failed final save must be able to veto the OS close request.
	var tree := get_tree()
	if get_parent() == tree.root:
		_previous_auto_quit = tree.auto_accept_quit
		tree.auto_accept_quit = false
		tree.root.close_requested.connect(_flush_and_quit)
	_ensure_translations_loaded()

	_registry = ContentRegistry.create_m1_default()
	_fps_governor = FrameRateGovernor.new()

	_save_manager = SaveManager.new()
	_save_manager.name = "SaveManager"
	_save_manager.configure(save_file_path, _registry)
	add_child(_save_manager)

	var startup_toast := [""]
	var on_startup_recovered := func() -> void: startup_toast[0] = "TOAST_SAVE_RECOVERED"
	var on_startup_reset := func() -> void: startup_toast[0] = "TOAST_SAVE_RESET"
	_save_manager.save_recovered_from_backup.connect(on_startup_recovered)
	_save_manager.save_reset_to_default.connect(on_startup_reset)

	var state := _save_manager.load_save()
	_save_manager.save_recovered_from_backup.disconnect(on_startup_recovered)
	_save_manager.save_reset_to_default.disconnect(on_startup_reset)
	_save_manager.save_recovered_from_backup.connect(func() -> void: _show_toast(tr("TOAST_SAVE_RECOVERED")))
	_save_manager.save_reset_to_default.connect(func() -> void: _show_toast(tr("TOAST_SAVE_RESET")))

	var wp: Dictionary = state["window_prefs"]
	TranslationServer.set_locale(str(wp.get("locale", "zh_CN")))
	if not startup_toast[0].is_empty():
		_show_toast(tr(startup_toast[0]))

	_fps_governor.set_fps_cap_mode(str(wp.get("fps_cap_mode", "auto")))
	_fps_governor.power_save_changed.connect(_apply_power_save_to_shaders)
	_fps_governor.target_fps_changed.connect(_apply_engine_fps)
	_fps_governor.low_fps_power_save_recommended.connect(func() -> void: _show_toast(tr("TOAST_LOW_FPS_POWER_SAVE")))
	set_power_save_enabled(bool(wp.get("power_save", false)))

	_window_manager = WindowManager.new()
	_window_manager.name = "WindowManager"
	add_child(_window_manager)
	_window_manager.mode_changed.connect(_on_window_mode_changed)
	_window_manager.always_on_top_changed.connect(_on_always_on_top_changed)
	_window_manager.apply_preferences(wp)

	_tray_bridge = TrayBridge.new()
	_tray_bridge.name = "TrayBridge"
	add_child(_tray_bridge)
	_tray_bridge.bind(_window_manager, _flush_and_quit)

	_wire_hud()
	_apply_engine_fps(_fps_governor.current_target_fps)


func _ensure_translations_loaded() -> void:
	if not TranslationServer.get_loaded_locales().is_empty():
		return
	if not FileAccess.file_exists(TRANSLATIONS_CSV_PATH):
		return
	var file := FileAccess.open(TRANSLATIONS_CSV_PATH, FileAccess.READ)
	if file == null:
		return

	var header: PackedStringArray = file.get_csv_line()
	if header.size() < 2:
		file.close()
		return

	var translations: Array[Translation] = []
	for col in range(1, header.size()):
		var t := Translation.new()
		t.locale = header[col].strip_edges()
		translations.append(t)

	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() < 2:
			continue
		var key := row[0].strip_edges()
		if key.is_empty():
			continue
		for col in range(1, mini(row.size(), header.size())):
			var msg := row[col]
			if not msg.is_empty():
				translations[col - 1].add_message(key, msg)

	file.close()
	for t in translations:
		if not t.locale.is_empty():
			TranslationServer.add_translation(t)


func _exit_tree() -> void:
	var tree := get_tree()
	if tree.root.close_requested.is_connected(_flush_and_quit):
		tree.root.close_requested.disconnect(_flush_and_quit)
		tree.auto_accept_quit = _previous_auto_quit


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_flush_and_quit()
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_is_mouse_interacting = true
		_sync_hud_visibility()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _keyboard_hud:
		_end_keyboard_hud()
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		_is_mouse_interacting = false
		_sync_hud_visibility()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _window_manager != null and _window_manager.current_mode == WindowLayoutMath.WindowMode.EDGE_CAT:
			_window_manager.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			_debug_visible = not _debug_visible
			var dbg := _hud_root.get_node_or_null("DebugBadge") as Control
			if dbg != null:
				dbg.visible = _debug_visible
		elif _window_manager != null:
			_handle_hud_key(event)


func _handle_hud_key(event: InputEventKey) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and not _hud_root.is_ancestor_of(focus):
		return
	if _keyboard_hud and event.is_action_pressed("ui_cancel", false, true):
		_end_keyboard_hud()
		get_viewport().set_input_as_handled()
		return
	if focus != null:
		return

	# Tab needs an initial focus owner; only Enter/Space should expand the cat.
	var backward := event.is_action_pressed("ui_focus_prev", false, true)
	if _window_manager.current_mode == WindowLayoutMath.WindowMode.EDGE_CAT:
		if not event.is_action_pressed("ui_accept", false, true):
			return
		_window_manager.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR)
	elif not backward and not event.is_action_pressed("ui_focus_next", false, true):
		return

	_keyboard_hud = true
	_sync_hud_visibility()
	var target := "TopBar/RainSlider" if backward else "TopBar/BtnBar"
	(_hud_root.get_node(target) as Control).grab_focus()
	get_viewport().set_input_as_handled()


func _end_keyboard_hud() -> void:
	_keyboard_hud = false
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and _hud_root.is_ancestor_of(focus):
		focus.release_focus()
	_sync_hud_visibility()


func _process(delta: float) -> void:
	if _fps_governor == null or _window_manager == null:
		return
	var is_full := _window_manager.current_mode == WindowLayoutMath.WindowMode.FULL_WINDOW
	var measured := Engine.get_frames_per_second()
	_fps_governor.step(delta, measured, _is_mouse_interacting, is_full)

	if _debug_visible:
		var dbg := _hud_root.get_node_or_null("DebugBadge") as Label
		if dbg != null:
			dbg.text = "FPS: %d / Cap: %d | Mode: %s | Recalcs: %d | PowerSave: %s" % [
				int(measured),
				_fps_governor.current_target_fps,
				WindowLayoutMath.mode_to_string(_window_manager.current_mode),
				_window_manager.passthrough_recalc_count,
				str(_fps_governor.power_save),
			]


func set_power_save_enabled(enabled: bool) -> void:
	if _fps_governor != null:
		_fps_governor.set_power_save(enabled)
	_apply_power_save_to_shaders(enabled)
	if _save_manager != null:
		_save_manager.data["window_prefs"]["power_save"] = enabled
	_sync_window_prefs_to_save()
	var ps_btn := _hud_root.get_node_or_null("TopBar/BtnPowerSave") as CheckButton
	if ps_btn != null and ps_btn.button_pressed != enabled:
		ps_btn.set_pressed_no_signal(enabled)


func set_rain_intensity(value: float) -> void:
	var intensity := clampf(value, 0.0, 1.0)
	var mat := _rain_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("rain_intensity", intensity)
	if _save_manager != null:
		_save_manager.data["window_prefs"]["rain_intensity"] = intensity


func _apply_power_save_to_shaders(enabled: bool) -> void:
	var rain_mat := _rain_rect.material as ShaderMaterial
	if rain_mat != null:
		rain_mat.set_shader_parameter("power_save", enabled)
	var glow_mat := _lamp_glow_rect.material as ShaderMaterial
	if glow_mat != null:
		glow_mat.set_shader_parameter("power_save", enabled)


func _apply_engine_fps(fps: int) -> void:
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = fps


func _on_window_mode_changed(mode: WindowLayoutMath.WindowMode) -> void:
	_backdrop_art.set_window_mode(mode)
	_interior_art.set_window_mode(mode)
	_props_art.set_window_mode(mode)
	var is_edge_cat := mode == WindowLayoutMath.WindowMode.EDGE_CAT
	if is_edge_cat:
		_keyboard_hud = false
	_rain_rect.visible = not is_edge_cat
	_lamp_glow_rect.visible = not is_edge_cat
	var is_full := mode == WindowLayoutMath.WindowMode.FULL_WINDOW
	var bay_uv := Vector4(0.08, 0.08, 0.84, 0.64) if is_full else Vector4(0.18, 0.16, 0.64, 0.64)
	var sill_uv := Vector4(0.02, 0.70, 0.96, 0.30) if is_full else Vector4(0.02, 0.78, 0.96, 0.22)
	var rain_mat := _rain_rect.material as ShaderMaterial
	if rain_mat != null:
		rain_mat.set_shader_parameter("bay_uv_rect", bay_uv)
	var glow_mat := _lamp_glow_rect.material as ShaderMaterial
	if glow_mat != null:
		glow_mat.set_shader_parameter("bay_uv_rect", bay_uv)
		glow_mat.set_shader_parameter("sill_uv_rect", sill_uv)
	_sync_hud_visibility()
	_sync_window_prefs_to_save()


func _on_always_on_top_changed(_enabled: bool) -> void:
	_sync_window_prefs_to_save()


func _sync_hud_visibility() -> void:
	# Window notifications may arrive before the @onready HUD binding.
	# apply_preferences() will resync using the latest mouse state.
	if not is_instance_valid(_hud_root):
		return
	var show_hud := false
	if _window_manager != null:
		var mode := _window_manager.current_mode
		show_hud = mode == WindowLayoutMath.WindowMode.FULL_WINDOW
		if mode == WindowLayoutMath.WindowMode.COMPANION_BAR:
			show_hud = _is_mouse_interacting or _keyboard_hud
		_window_manager.set_hud_visible(show_hud)
	_set_hud_controls_visible(show_hud)


func _wire_hud() -> void:
	var bar_btn := _hud_root.get_node_or_null("TopBar/BtnBar") as Button
	var full_btn := _hud_root.get_node_or_null("TopBar/BtnFull") as Button
	var cat_btn := _hud_root.get_node_or_null("TopBar/BtnCat") as Button
	var ps_btn := _hud_root.get_node_or_null("TopBar/BtnPowerSave") as CheckButton
	var rain_slider := _hud_root.get_node_or_null("TopBar/RainSlider") as HSlider

	if bar_btn != null:
		bar_btn.text = tr("HUD_MODE_BAR")
		bar_btn.pressed.connect(func() -> void: _window_manager.set_mode(WindowLayoutMath.WindowMode.COMPANION_BAR))
	if full_btn != null:
		full_btn.text = tr("HUD_MODE_FULL")
		full_btn.pressed.connect(func() -> void: _window_manager.set_mode(WindowLayoutMath.WindowMode.FULL_WINDOW))
	if cat_btn != null:
		cat_btn.text = tr("HUD_MODE_EDGE_CAT")
		cat_btn.pressed.connect(func() -> void: _window_manager.set_mode(WindowLayoutMath.WindowMode.EDGE_CAT))
	if ps_btn != null:
		ps_btn.text = tr("HUD_POWER_SAVE")
		ps_btn.set_pressed_no_signal(_fps_governor.power_save)
		ps_btn.toggled.connect(set_power_save_enabled)
	if rain_slider != null:
		rain_slider.tooltip_text = tr("HUD_RAIN_LABEL")
		rain_slider.set_value_no_signal(_save_manager.data["window_prefs"]["rain_intensity"])
		set_rain_intensity(rain_slider.value)
		rain_slider.value_changed.connect(set_rain_intensity)


func _set_hud_controls_visible(visible: bool) -> void:
	var top_bar := _hud_root.get_node_or_null("TopBar") as Control
	if top_bar != null:
		top_bar.visible = visible


func _show_toast(message: String) -> void:
	var toast := _hud_root.get_node_or_null("ToastLabel") as Label
	if toast == null:
		return
	toast.text = message
	toast.visible = true
	var timer := get_tree().create_timer(4.5)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(toast):
			toast.visible = false
	)


func _sync_window_prefs_to_save() -> void:
	if _save_manager == null or _window_manager == null:
		return
	var wp: Dictionary = _save_manager.data["window_prefs"]
	var exported := _window_manager.export_preferences()
	for k in exported.keys():
		wp[k] = exported[k]
	if _fps_governor != null:
		wp["power_save"] = _fps_governor.power_save
		wp["fps_cap_mode"] = _fps_governor.fps_cap_mode


func _flush_and_quit() -> void:
	# A window close may arrive as both a signal and a notification.
	if _quit_pending or (_save_failed_dialog != null and _save_failed_dialog.visible):
		return
	_quit_pending = true
	if _save_manager != null and _window_manager != null:
		_sync_window_prefs_to_save()
		if not _save_manager.save_atomic(_save_manager.data):
			# A close notification can arrive while the scene tree is locked.
			_offer_save_retry.call_deferred()
			return
	get_tree().quit()


func _offer_save_retry() -> void:
	_quit_pending = false
	if not is_inside_tree():
		return
	if _save_failed_dialog == null:
		var dialog := ConfirmationDialog.new()
		dialog.name = "SaveFailedDialog"
		# The 160x120 edge-cat window cannot contain this prompt.
		dialog.force_native = DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS)
		dialog.title = tr("Save failed")
		dialog.dialog_text = tr("Your latest changes could not be saved. Try again before quitting.")
		dialog.ok_button_text = tr("Retry save")
		dialog.cancel_button_text = tr("Keep playing")
		dialog.add_button(tr("Quit without saving"), true, "discard")
		dialog.confirmed.connect(_flush_and_quit, CONNECT_DEFERRED)
		dialog.custom_action.connect(func(action: StringName) -> void:
			if action == &"discard":
				_quit_pending = true
				get_tree().quit()
		)
		add_child(dialog)
		_save_failed_dialog = dialog
	_save_failed_dialog.popup_centered()
	_save_failed_dialog.get_ok_button().grab_focus()

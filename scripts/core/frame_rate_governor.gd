class_name FrameRateGovernor
extends RefCounted

signal target_fps_changed(fps: int)
signal power_save_changed(enabled: bool)
signal low_fps_power_save_recommended()

const IDLE_FPS: int = 30
const ACTIVE_FPS: int = 60
const COOLDOWN_SEC: float = 3.0
const LOW_FPS_THRESHOLD: float = 24.0
const LOW_FPS_SUSTAIN_SEC: float = 5.0

var fps_cap_mode: String = "auto"
var power_save: bool = false
var current_target_fps: int = IDLE_FPS

var _cooldown_remaining: float = 0.0
var _low_fps_elapsed: float = 0.0
var _low_fps_prompted: bool = false


func set_fps_cap_mode(mode: String) -> void:
	if not SaveSchema.VALID_FPS_MODES.has(mode):
		return
	fps_cap_mode = mode


func set_power_save(enabled: bool) -> void:
	if power_save == enabled:
		return
	power_save = enabled
	_low_fps_elapsed = 0.0
	if not enabled:
		_low_fps_prompted = false
	power_save_changed.emit(power_save)


func step(delta: float, measured_fps: float, is_interacting: bool, is_full_window: bool) -> int:
	var dt := maxf(0.0, delta)
	var desired := IDLE_FPS

	match fps_cap_mode:
		"30":
			desired = IDLE_FPS
			_cooldown_remaining = 0.0
		"60":
			desired = ACTIVE_FPS
			_cooldown_remaining = 0.0
		_:
			if is_interacting or is_full_window:
				desired = ACTIVE_FPS
				_cooldown_remaining = COOLDOWN_SEC
			elif _cooldown_remaining > 0.0:
				_cooldown_remaining = maxf(0.0, _cooldown_remaining - dt)
				desired = ACTIVE_FPS if _cooldown_remaining > 0.0 else IDLE_FPS
			else:
				desired = IDLE_FPS

	if desired != current_target_fps:
		current_target_fps = desired
		target_fps_changed.emit(current_target_fps)

	# Low-FPS watchdog (Spec §4): <24fps continuously for 5s when not in power save
	if power_save or _low_fps_prompted:
		_low_fps_elapsed = 0.0
	elif measured_fps > 0.0 and measured_fps < LOW_FPS_THRESHOLD:
		_low_fps_elapsed += dt
		if _low_fps_elapsed >= LOW_FPS_SUSTAIN_SEC:
			_low_fps_prompted = true
			low_fps_power_save_recommended.emit()
	else:
		_low_fps_elapsed = 0.0

	return current_target_fps

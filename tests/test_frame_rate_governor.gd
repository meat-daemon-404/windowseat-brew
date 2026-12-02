extends GutTest


func test_auto_mode_boosts_to_60_on_interaction_and_cools_down_after_3s() -> void:
	var gov := FrameRateGovernor.new()
	assert_eq(gov.current_target_fps, 30)

	# Hover/interact boosts immediately to 60
	var fps := gov.step(0.1, 30.0, true, false)
	assert_eq(fps, 60)

	# Leaving interaction holds 60 for 2.9s, then drops to 30 at >= 3.0s
	fps = gov.step(2.9, 60.0, false, false)
	assert_eq(fps, 60, "Must stay 60fps before 3s cooldown completes")
	fps = gov.step(0.15, 60.0, false, false)
	assert_eq(fps, 30, "Must return to 30fps after 3s idle")


func test_full_window_keeps_60_in_auto_mode_and_manual_caps_override() -> void:
	var gov := FrameRateGovernor.new()
	assert_eq(gov.step(0.5, 60.0, false, true), 60, "Full window runs at 60fps in auto mode")

	gov.set_fps_cap_mode("30")
	assert_eq(gov.step(0.5, 60.0, true, true), 30, "Manual 30 cap overrides interaction/full window")

	gov.set_fps_cap_mode("60")
	assert_eq(gov.step(5.0, 60.0, false, false), 60, "Manual 60 cap never cools down")


func test_low_fps_below_24_for_5s_emits_power_save_recommendation_once() -> void:
	var gov := FrameRateGovernor.new()
	watch_signals(gov)

	# 4.5s below 24fps -> no prompt yet
	for _i in range(9):
		gov.step(0.5, 20.0, false, false)
	assert_signal_not_emitted(gov, "low_fps_power_save_recommended")

	# Brief recovery above 24fps resets accumulator
	gov.step(0.5, 28.0, false, false)
	for _i in range(9):
		gov.step(0.5, 18.0, false, false)
	assert_signal_not_emitted(gov, "low_fps_power_save_recommended")

	# Crossing 5.0s continuous low FPS triggers exactly once
	gov.step(0.6, 18.0, false, false)
	assert_signal_emit_count(gov, "low_fps_power_save_recommended", 1)
	gov.step(2.0, 15.0, false, false)
	assert_signal_emit_count(gov, "low_fps_power_save_recommended", 1, "Must not spam prompt")


func test_low_fps_watchdog_is_silent_when_power_save_already_enabled() -> void:
	var gov := FrameRateGovernor.new()
	gov.set_power_save(true)
	watch_signals(gov)

	for _i in range(15):
		gov.step(0.5, 16.0, false, false)
	assert_signal_not_emitted(gov, "low_fps_power_save_recommended")

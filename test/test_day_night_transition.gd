extends SceneTree

const AnalogClockScript = preload("res://scenes/ui/hud/analog_clock.gd")

## Automated test suite verifying interactive tap-to-transition Day/Night system:
## - Switching Day to Night specifically targets 6:00 PM (18:00 nightfall)
## - Switching Night to Day specifically targets 6:00 AM (06:00 morning daylight)
## - Smooth, continuous atmospheric color change (CanvasModulate) across authentic lighting keyframes
## - Reliable clock tap detection and duplicate-call cancellation immunity
func _init() -> void:
	_run_tests.call_deferred()

func _run_tests() -> void:
	print("--- Running Day/Night Tap Transition & Color Animation Verification ---")
	
	var main_scene_res = load("res://scenes/world/barrio_map/barrio_map.tscn")
	if main_scene_res == null:
		push_error("FAILED: Unable to load barrio_map.tscn")
		quit(1)
		return
	
	var scene_node = main_scene_res.instantiate()
	root.add_child(scene_node)
	
	var dnc: DayNightCycle = scene_node.get_node_or_null("DayNightCycle")
	if dnc == null:
		push_error("FAILED: DayNightCycle node not found in barrio_map.tscn")
		quit(1)
		return
	
	var hud: DayNightHUD = scene_node.get_node_or_null("DayNightHUD")
	if hud == null:
		push_error("FAILED: DayNightHUD node not found in barrio_map.tscn")
		quit(1)
		return
	
	var clock: AnalogClock = hud.get_node_or_null("%AnalogClock") as AnalogClock
	if clock == null:
		push_error("FAILED: AnalogClock node not found in DayNightHUD")
		quit(1)
		return

	print("[PASS] Test 1: BarrioMap, DayNightCycle, DayNightHUD, and AnalogClock instantiated successfully")

	# -----------------------------------------------------------------------------------------
	# TEST 2: Verify AnalogClock Tap Signals (Analog Dial vs Digital Time Parchment)
	# -----------------------------------------------------------------------------------------
	print("\n[TEST 2] Verifying AnalogClock Tap Signals and Touch/Click Detection")
	var tap_state = {
		"tapped": false,
		"analog_tapped": false,
		"digital_tapped": false
	}
	clock.tapped.connect(func(): tap_state.tapped = true)
	clock.analog_time_tapped.connect(func(): tap_state.analog_tapped = true)
	clock.digital_time_tapped.connect(func(): tap_state.digital_tapped = true)

	# Simulate tap on the analog clock dial (left side)
	clock.handle_tap(Vector2(50.0, 50.0))
	assert(tap_state.tapped == true, "Expected tapped signal to fire for analog clock tap")
	assert(tap_state.analog_tapped == true, "Expected analog_time_tapped signal to fire for left side tap")
	assert(tap_state.digital_tapped == false, "digital_time_tapped should not fire for dial tap")
	print("  [PASS] Left-side tap emits tapped + analog_time_tapped")

	OS.delay_msec(360)

	# Simulate tap on digital time parchment UI (right side)
	tap_state.tapped = false
	tap_state.analog_tapped = false
	tap_state.digital_tapped = false
	clock.handle_tap(Vector2(200.0, 50.0))
	assert(tap_state.tapped == true, "Expected tapped signal to fire for digital time UI tap")
	assert(tap_state.digital_tapped == true, "Expected digital_time_tapped signal to fire for right side tap")
	assert(tap_state.analog_tapped == false, "analog_time_tapped should not fire for parchment tap")
	print("  [PASS] Right-side tap emits tapped + digital_time_tapped")

	# -----------------------------------------------------------------------------------------
	# TEST 3: Verify Smooth Color Transition from Day to Night (13:00 -> 18:00 / 6:00 PM)
	# -----------------------------------------------------------------------------------------
	print("\n[TEST 3] Verifying Day -> Night Smooth Atmospheric Color Transition to 6:00 PM (18:00)")
	dnc.set_time(13.0) # 1:00 PM Daytime
	assert(dnc.is_day() == true, "Should start in daytime at 13:00")
	var initial_color := dnc.color
	print("  Initial Day ambient color at 13:00: ", initial_color)

	var transition_state = {
		"started": false,
		"target_is_night": false,
		"steps_count": 0,
		"colors_recorded": [],
		"curfew_fired": false,
		"completed": false,
		"final_is_night": false
	}

	dnc.transition_started.connect(func(is_night_target: bool, _dur: float):
		transition_state.started = true
		transition_state.target_is_night = is_night_target
	)
	dnc.transition_step.connect(func(_h: float, c: Color):
		transition_state.steps_count += 1
		transition_state.colors_recorded.append(c)
	)
	dnc.curfew_started.connect(func():
		transition_state.curfew_fired = true
	)
	dnc.transition_completed.connect(func(is_night_res: bool):
		transition_state.completed = true
		transition_state.final_is_night = is_night_res
	)

	# Trigger transition to night via toggle_day_night
	dnc.toggle_day_night(0.35)
	assert(dnc.is_transitioning == true, "dnc.is_transitioning should be true during transition")
	assert(transition_state.started == true, "transition_started signal should have fired")
	assert(transition_state.target_is_night == true, "transition_started target should be night")

	# Wait for transition to complete
	var frames := 0
	while not transition_state.completed and frames < 80:
		await process_frame
		frames += 1

	assert(transition_state.completed == true, "Transition to 6:00 PM night should complete")
	assert(dnc.is_transitioning == false, "dnc.is_transitioning should be false after completion")
	assert(dnc.is_night() == true, "Should be night after transition")
	assert(is_equal_approx(dnc.current_hour, 18.0), "Expected current_hour to reach exactly 18.0 (6:00 PM), got: %f" % dnc.current_hour)
	assert(transition_state.curfew_fired == false, "Nightfall must not trigger 9 PM curfew")
	assert(transition_state.steps_count >= 1, "Expected intermediate transition step frames with color updates")

	var final_color := dnc.color
	print("  Final Night color at 18:00 (6:00 PM): ", final_color)
	assert(final_color.r < initial_color.r, "Curfew 18:00 color red channel should be darker than afternoon")
	print("  [PASS] Day -> Night transition smoothly animated to 6:00 PM (18:00) with authentic sunset ambient color!")

	# -------------------------------------------------------------
	# TEST 4: Verify Night -> Day Switching (18:00 -> 06:00 AM)
	# -------------------------------------------------------------
	print("\n[TEST 4] Verifying Night -> Day Switch at 18:00 (transitions to 06:00 AM morning)")
	assert(dnc.is_night() == true, "Should currently be night at 18:00")
	var start_day := dnc.current_day
	
	var day_events = {
		"day_tick": false,
		"curfew_ended": false,
		"morning_started": false,
		"completed": false
	}
	dnc.day_tick.connect(func(_d): day_events.day_tick = true)
	dnc.curfew_ended.connect(func(): day_events.curfew_ended = true)
	dnc.morning_started.connect(func(): day_events.morning_started = true)
	dnc.transition_completed.connect(func(is_night_res: bool):
		if not is_night_res:
			day_events.completed = true
	)

	# Toggle day/night from 18:00 -> should transition to 06:00 AM
	dnc.toggle_day_night(0.35)
	assert(dnc.is_transitioning == true, "Should be transitioning to day")

	frames = 0
	while not day_events.completed and frames < 80:
		await process_frame
		frames += 1

	assert(day_events.completed == true, "Night -> Day transition should complete")
	assert(dnc.is_day() == true, "Should be daytime after transition")
	assert(is_equal_approx(dnc.current_hour, 6.0), "Expected current_hour to reach 06:00 AM, got: %f" % dnc.current_hour)
	assert(dnc.current_day == start_day + 1, "Expected day counter to advance by 1 crossing midnight")
	assert(day_events.day_tick == true, "day_tick signal should fire when crossing midnight")
	assert(day_events.curfew_ended == true, "Overnight transition crosses 9 PM enforcement and 5 AM lifting")
	assert(day_events.morning_started == true, "morning_started signal should fire as dawn arrives")
	print("  [PASS] 18:00 Night -> 06:00 AM Day switch confirmed (smooth atmosphere, curfew lifted, morning daylight)")

	# -------------------------------------------------------------
	# TEST 5: Verify Duplicate / Re-entrant Tap Safety
	# -------------------------------------------------------------
	print("\n[TEST 5] Verifying Duplicate Tap Does Not Abort Transition")
	dnc.set_time(13.0)
	dnc.toggle_day_night(0.4)
	assert(dnc.is_transitioning == true, "Transition toward 18:00 night started")
	
	# Repeated call to toggle_day_night with the same target in the same/next frame
	dnc.toggle_day_night(0.4)
	assert(dnc.is_transitioning == true, "Transition must NOT abort or reset on duplicate call")

	var dup_state = {"completed": false}
	dnc.transition_completed.connect(func(is_night_res: bool):
		if is_night_res:
			dup_state.completed = true
	)

	frames = 0
	while not dup_state.completed and frames < 80:
		await process_frame
		frames += 1

	assert(dup_state.completed == true, "Transition should successfully reach 6:00 PM despite duplicate call")
	assert(is_equal_approx(dnc.current_hour, 18.0), "Expected current_hour to reach 18.0")
	print("  [PASS] Duplicate call safety verified (transition successfully completed without interruption)")

	# -------------------------------------------------------------
	# TEST 6: Verify Full HUD Integration via Clock Tap to 6:00 PM
	# -------------------------------------------------------------
	print("\n[TEST 6] Verifying HUD Clock Tap Drives Transition to 6:00 PM")
	dnc.set_time(13.0)
	OS.delay_msec(360)

	var hud_completed = {"done": false}
	dnc.transition_completed.connect(func(is_n: bool):
		if is_n:
			hud_completed.done = true
	)

	# Tap clock via HUD (test with 0.35s duration)
	dnc.transition_duration = 0.35
	clock.handle_tap()
	assert(dnc.is_transitioning == true, "Tapping AnalogClock should start transition to 6:00 PM")

	frames = 0
	while not hud_completed.done and frames < 80:
		await process_frame
		frames += 1

	assert(hud_completed.done == true, "HUD clock tap transition to night should complete")
	assert(is_equal_approx(dnc.current_hour, 18.0), "Time should reach 18:00 (6:00 PM) from HUD tap")
	assert(dnc.is_night() == true, "Game atmosphere should be nocturnal / curfew")
	print("  [PASS] Clock tap successfully triggers full atmospheric transition to 6:00 PM (18:00)")

	print("\n=========================================================")
	print("ALL DAY/NIGHT TAP TRANSITION TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

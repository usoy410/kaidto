extends SceneTree

const AnalogClockScript = preload("res://scenes/ui/hud/analog_clock.gd")

## Automated test verifying DayNightCycle and DayNightHUD logic, signals, and curfew events.
func _init() -> void:
	print("--- Running DayNightCycle & HUD Verification ---")
	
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
	
	print("[PASS] Nodes successfully instantiated in barrio_map")
	
	# Verify initial values
	assert(dnc.current_day == 1, "Expected initial day to be 1")
	assert(is_equal_approx(dnc.current_hour, 13.0), "Expected initial hour to be 13.0 (1:00 PM)")
	print("[PASS] Initial hour (13.0 / 1:00 PM) and Day (1) verified")
	
	# Verify time formatting
	var time_str = dnc.get_time_string_12h()
	print("Formatted initial time: ", time_str)
	assert(time_str == "01:00 PM", "Expected 01:00 PM but got " + time_str)
	print("[PASS] 12-hour time string formatting verified")
	
	# Verify color interpolation at 13:00
	var color_13 = dnc.get_color_for_hour(13.0)
	print("Sky color at 13:00: ", color_13)
	assert(color_13.r > 0.8 and color_13.g > 0.8, "Afternoon color should be bright")
	print("[PASS] Daytime color verified")
	
	# Track curfew signal
	var curfew_state = {"triggered": false}
	dnc.curfew_started.connect(func(): curfew_state.triggered = true)
	
	# Advance to 17:30 (Dapit-hapon)
	dnc.set_time(17.5)
	assert(dnc.current_period == DayNightCycle.TimePeriod.DAPIT_HAPON, "Expected DAPIT_HAPON period at 17:30")
	print("[PASS] Dapit-hapon (sunset) period transition verified")
	
	# Nightfall permits play without starting curfew enforcement.
	dnc.set_time(18.0)
	assert(dnc.is_night() and not dnc.is_curfew_active)
	assert(not curfew_state.triggered)
	assert(dnc.current_period == DayNightCycle.TimePeriod.ANGELUS)
	var warnings := {"count": 0}
	dnc.curfew_warning.connect(func(): warnings.count += 1)
	dnc.set_time(20.5)
	dnc.set_time(20.5)
	assert(warnings.count == 1, "Warn once at 8:30 PM, even on forced reevaluation")
	assert(not dnc.is_curfew_active)
	dnc.set_time(21.0)
	assert(dnc.is_curfew_active and curfew_state.triggered)
	dnc.set_time(5.0)
	assert(not dnc.is_curfew_active and dnc.is_night(), "Dawn curfew ends before daylight")
	dnc.set_time(6.0)
	assert(dnc.is_day())
	print("[PASS] 6 PM play, 8:30 PM warning, 9 PM curfew, separate morning transitions")

	# Advance to 22:00 (Gabi / Night)
	dnc.set_time(22.0)
	assert(dnc.current_period == DayNightCycle.TimePeriod.NIGHT, "Expected NIGHT period at 22:00")
	var color_night = dnc.get_color_for_hour(22.0)
	print("Sky color at 22:00 (night): ", color_night)
	assert(color_night.r < 0.2 and color_night.g <= 0.21, "Night color should be dark")
	print("[PASS] Night period and dark atmospheric CanvasModulate color verified")
	
	# Track day tick signal (compatible with reference)
	var day_state = {"fired": false, "day": 0}
	dnc.day_tick.connect(func(d): 
		day_state.fired = true
		day_state.day = d
	)
	
	# Simulate process delta crossing midnight
	dnc.set_time(23.99)
	dnc.minutes_per_second = 60.0 # 1 sec = 1 hour
	dnc._process(0.1) # advances 6 minutes -> passes 24.0
	assert(day_state.fired == true, "day_tick signal should fire when crossing midnight")
	assert(day_state.day == 2, "Day should advance to 2")
	# Test analog clock hand rotation across cardinal hours
	var hand_node = hud.get_node_or_null("%ClockHand")
	assert(hand_node != null, "ClockHand node should be present on DayNightHUD")
	hud.clock_hand = hand_node
	
	# 18:00 (Curfew / Orasyon -> North / Up towards divider)
	hud._update_clock_hand(18.0)
	var rot_18 = hud.clock_hand.rotation_degrees
	assert(is_equal_approx(rot_18, 270.0 - AnalogClockScript.HAND_REST_ANGLE_DEG), "18:00 should point North (270 deg)")
	
	# 12:00 (Noon / Tanghali -> West / Left towards Sun)
	hud._update_clock_hand(12.0)
	var rot_12 = hud.clock_hand.rotation_degrees
	assert(is_equal_approx(rot_12, 180.0 - AnalogClockScript.HAND_REST_ANGLE_DEG), "12:00 should point West (180 deg, towards Sun)")
	
	# 06:00 (Dawn / Bukang-liwayway -> South / Down towards bottom tie)
	hud._update_clock_hand(6.0)
	var rot_6 = hud.clock_hand.rotation_degrees
	assert(is_equal_approx(rot_6, 90.0 - AnalogClockScript.HAND_REST_ANGLE_DEG), "06:00 should point South (90 deg, towards Dawn)")
	
	# 00:00 (Midnight / Hatinggabi -> East / Right towards Moon)
	hud._update_clock_hand(0.0)
	var rot_0 = hud.clock_hand.rotation_degrees
	assert(is_equal_approx(rot_0, 0.0 - AnalogClockScript.HAND_REST_ANGLE_DEG), "00:00 should point East (0 deg, towards Moon)")
	print("[PASS] Analog clock hand rotations verified (18:00 North, 12:00 Sun, 06:00 Dawn, 00:00 Moon)")

	print("\nALL DAY/NIGHT CYCLE AND HUD TESTS PASSED SUCCESSFULLY!")
	quit(0)

extends SceneTree

## Automated test suite verifying the FastForwardButton HUD component:
## Texture assignment, tactile state feedback, 4x speed DayNightCycle acceleration,
## hotkey dispatch, and full barrio_map / DayNightHUD integration.
func _init() -> void:
	print("--- Running FastForwardButton Verification ---")

	# -------------------------------------------------------------
	# TEST 1: Scene Loading & Node Structure
	# -------------------------------------------------------------
	print("\n[TEST 1] Scene Loading & Node Structure")
	var btn_scene_res := load("res://scenes/ui/fast_forward_button/fast_forward_button.tscn") as PackedScene
	assert(btn_scene_res != null, "Failed to load fast_forward_button.tscn")

	var ff_btn := btn_scene_res.instantiate() as FastForwardButton
	assert(ff_btn != null, "Failed to instantiate FastForwardButton")
	root.add_child(ff_btn)


	# Verify texture
	assert(ff_btn.texture_normal != null, "FastForwardButton texture_normal should not be null")
	assert(ff_btn.texture_normal.resource_path == "res://assets/ui/fastforward_button.png", "Texture must be assets/ui/fastforward_button.png")
	print("  [PASS] Button texture correctly assigned to fastforward_button.png")

	# Verify sub-nodes
	assert(ff_btn._get_speed_badge() != null, "SpeedBadge node should exist")
	assert(ff_btn._get_speed_label() != null, "SpeedLabel node should exist")
	assert(ff_btn._get_speed_label().text == "4x", "SpeedLabel should display '4x'")
	assert(ff_btn._get_keyboard_hint() != null, "KeyboardHint node should exist")
	print("  [PASS] SpeedBadge ('4x') and KeyboardHint ('4') sub-nodes verified")

	# Verify initial state
	assert(ff_btn.is_active == false, "Button should initially be inactive")
	print("  [PASS] Button initially in inactive state")

	# -------------------------------------------------------------
	# TEST 2: Toggle Logic & Modulate State Feedback
	# -------------------------------------------------------------
	print("\n[TEST 2] Toggle Logic & Modulate State Feedback")
	ff_btn.toggle()
	assert(ff_btn.is_active == true, "Calling toggle() should activate button")
	assert(ff_btn.modulate == ff_btn.active_modulate, "Active button should use active_modulate glow")

	ff_btn.toggle()
	assert(ff_btn.is_active == false, "Calling toggle() again should deactivate button")
	assert(ff_btn.modulate == ff_btn.inactive_modulate, "Inactive button should use inactive_modulate tint")
	print("  [PASS] Toggle state and active/inactive modulate feedback verified")

	# -------------------------------------------------------------
	# TEST 3: Keyboard Hotkey [4]
	# -------------------------------------------------------------
	print("\n[TEST 3] Keyboard Hotkey [4]")
	var key_event := InputEventKey.new()
	key_event.pressed = true
	key_event.keycode = KEY_4
	key_event.physical_keycode = KEY_4
	ff_btn._unhandled_input(key_event)
	assert(ff_btn.is_active == true, "Key 4 press should toggle fast forward ON")

	ff_btn._unhandled_input(key_event)
	assert(ff_btn.is_active == false, "Second Key 4 press should toggle fast forward OFF")
	print("  [PASS] Key [4] hotkey toggles button state correctly")

	ff_btn.queue_free()

	# -------------------------------------------------------------
	# TEST 4: DayNightCycle 4x Time Acceleration
	# -------------------------------------------------------------
	print("\n[TEST 4] DayNightCycle 4x Time Acceleration")
	var cycle_scene_res := load("res://scenes/world/day_night_cycle/day_night_cycle.tscn") as PackedScene
	assert(cycle_scene_res != null, "Failed to load day_night_cycle.tscn")
	var cycle := cycle_scene_res.instantiate() as DayNightCycle
	root.add_child(cycle)

	var ff_btn_with_cycle := btn_scene_res.instantiate() as FastForwardButton
	ff_btn_with_cycle.day_night_cycle = cycle
	root.add_child(ff_btn_with_cycle)


	# Initial cycle speed: 1.0x (1 in-game minute per second)
	assert(cycle.is_fast_forward == false, "Cycle should start with is_fast_forward = false")
	assert(is_equal_approx(cycle.time_multiplier, 1.0), "Cycle time_multiplier should start at 1.0")

	# Advance 15 seconds at 1.0x speed -> 15 in-game minutes = 0.25 hours
	var start_hour := cycle.current_hour
	cycle._process(15.0)
	var elapsed_1x := cycle.current_hour - start_hour
	assert(is_equal_approx(elapsed_1x, 0.25), "At 1x speed, 15s should advance 0.25h, got: %f" % elapsed_1x)
	print("  [PASS] 1x speed advances 0.25h in 15 seconds")

	# Toggle fast forward via button
	ff_btn_with_cycle._on_pressed()
	assert(cycle.is_fast_forward == true, "Button click should enable cycle fast forward")
	assert(is_equal_approx(cycle.time_multiplier, 4.0), "Cycle time_multiplier should become 4.0")
	assert(ff_btn_with_cycle.is_active == true, "Button should reflect active state")

	# Advance 15 seconds at 4.0x speed -> 60 in-game minutes = 1.0 hour
	start_hour = cycle.current_hour
	cycle._process(15.0)
	var elapsed_4x := cycle.current_hour - start_hour
	assert(is_equal_approx(elapsed_4x, 1.0), "At 4x speed, 15s should advance 1.0h, got: %f" % elapsed_4x)
	print("  [PASS] 4x speed advances exactly 1.0h in 15 seconds (4x acceleration confirmed)")

	# Toggle fast forward OFF
	ff_btn_with_cycle._on_pressed()
	assert(cycle.is_fast_forward == false, "Second click should disable fast forward")
	assert(is_equal_approx(cycle.time_multiplier, 1.0), "Cycle time_multiplier should return to 1.0")
	assert(ff_btn_with_cycle.is_active == false, "Button should reflect inactive state")

	# Direct cycle toggle syncs to button
	cycle.toggle_fast_forward()
	assert(ff_btn_with_cycle.is_active == true, "Direct cycle toggle should sync to button")
	cycle.toggle_fast_forward()
	assert(ff_btn_with_cycle.is_active == false, "Direct cycle untoggle should sync to button")
	print("  [PASS] Two-way synchronization between DayNightCycle and FastForwardButton confirmed")

	ff_btn_with_cycle.queue_free()
	cycle.queue_free()

	# -------------------------------------------------------------
	# TEST 5: Barrio Map & DayNightHUD Scene Integration
	# -------------------------------------------------------------
	print("\n[TEST 5] Barrio Map & DayNightHUD Scene Integration")
	var map_scene_res := load("res://scenes/world/barrio_map/barrio_map.tscn") as PackedScene
	assert(map_scene_res != null, "Failed to load barrio_map.tscn")
	var map := map_scene_res.instantiate()
	root.add_child(map)

	var hud := map.get_node_or_null("DayNightHUD") as DayNightHUD
	assert(hud != null, "DayNightHUD must exist in barrio_map")

	var hud_ff_btn := hud.get_node_or_null("%FastForwardButton") as FastForwardButton
	assert(hud_ff_btn != null, "FastForwardButton must exist in DayNightHUD")

	# Verify placement in the left side part
	assert(is_equal_approx(hud_ff_btn.offset_left, 24.0), "FastForwardButton offset_left must be 24.0 (left side alignment)")
	assert(is_equal_approx(hud_ff_btn.anchor_top, 0.5), "FastForwardButton anchor_top should be 0.5 (left side vertical center)")
	assert(is_equal_approx(hud_ff_btn.anchor_bottom, 0.5), "FastForwardButton anchor_bottom should be 0.5")
	print("  [PASS] FastForwardButton placed on left side with offset_left=24.0, vertically centered")

	map.queue_free()

	print("\n=========================================================")
	print("ALL FAST FORWARD BUTTON TESTS PASSED SUCCESSFULLY!")
	print("=========================================================")
	quit(0)

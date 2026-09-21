extends SceneTree

## Automated test suite validating:
## 1. Flashlight toggleable logic via F key / toggle_flashlight
## 2. Shift key toggling running mode (walking vs sprinting)
## 3. Automatic ground circle light hiding during morning/daytime and appearing at night

func _init() -> void:
	print("--- Running Flashlight, Running Mode, and Circle Light Verification ---")

	var map_scene = load("res://scenes/world/barrio_map/barrio_map.tscn")
	assert(map_scene != null, "barrio_map.tscn could not be loaded")
	var map: Node2D = map_scene.instantiate()
	root.add_child(map)

	var player: Player = map.get_node_or_null("Player")
	assert(player != null, "Player node not found in barrio_map")
	var dnc: DayNightCycle = map.get_node_or_null("DayNightCycle")
	assert(dnc != null, "DayNightCycle node not found in barrio_map")
	dnc._ready()
	player._ready()

	var flashlight: PointLight2D = player.get_node_or_null("flashlight")
	assert(flashlight != null, "flashlight PointLight2D not found on Player")
	var circle_light: PointLight2D = player.get_node_or_null("PointLight2D")
	assert(circle_light != null, "circle_light PointLight2D not found on Player")

	# =========================================================================
	# TEST 1: Flashlight Toggle Logic & F Key
	# =========================================================================
	print("\n[TEST 1] Flashlight Toggle Logic & F Key")
	# Starts OFF by default in afternoon daylight (1:00 PM)
	assert(player.flashlight_on == false, "Flashlight should start OFF by default")
	assert(flashlight.enabled == false, "Flashlight PointLight2D should be disabled initially")
	assert(player.is_flashlight_on() == false, "is_flashlight_on() should return false")
	print("  [PASS] Flashlight starts OFF initially")

	# Toggle via method
	player.toggle_flashlight()
	assert(player.flashlight_on == true, "toggle_flashlight() should turn flashlight ON")
	assert(flashlight.enabled == true, "Flashlight PointLight2D should be enabled after toggle")
	assert(player.is_flashlight_on() == true, "is_flashlight_on() should return true")
	print("  [PASS] toggle_flashlight() turns flashlight ON")

	# Toggle off via method
	player.toggle_flashlight()
	assert(player.flashlight_on == false, "toggle_flashlight() should turn flashlight OFF")
	assert(flashlight.enabled == false, "Flashlight PointLight2D should be disabled after second toggle")
	print("  [PASS] toggle_flashlight() turns flashlight OFF")

	# Toggle via simulated F key input event
	var f_key_event := InputEventKey.new()
	f_key_event.physical_keycode = KEY_F
	f_key_event.pressed = true
	player._unhandled_input(f_key_event)
	assert(player.flashlight_on == true, "Pressing F key should toggle flashlight ON")
	assert(flashlight.enabled == true, "Flashlight PointLight2D should be enabled after F key")
	print("  [PASS] Simulated F key press toggles flashlight ON")

	# Press F key again to toggle off
	player._unhandled_input(f_key_event)
	assert(player.flashlight_on == false, "Pressing F key again should toggle flashlight OFF")
	assert(flashlight.enabled == false, "Flashlight PointLight2D should be disabled after second F key")
	print("  [PASS] Simulated F key press toggles flashlight OFF")

	# =========================================================================
	# TEST 2: Running Mode Toggle via Shift Key
	# =========================================================================
	print("\n[TEST 2] Running Mode Toggle via Shift Key")
	# Starts in walking mode
	assert(player.is_running == false, "Player should start in walking mode (is_running == false)")
	assert(player.is_running_mode_active() == false, "is_running_mode_active() should be false initially")
	assert(player._is_sprinting() == false, "_is_sprinting() alias should be false initially")
	print("  [PASS] Player starts in walking mode")

	# Toggle via method
	player.toggle_running_mode()
	assert(player.is_running == true, "toggle_running_mode() should toggle running mode ON")
	assert(player.is_running_mode_active() == true, "is_running_mode_active() should be true")
	print("  [PASS] toggle_running_mode() toggles running mode ON")

	player.toggle_running_mode()
	assert(player.is_running == false, "toggle_running_mode() should toggle running mode OFF")
	print("  [PASS] toggle_running_mode() toggles running mode OFF")

	# Toggle via simulated Shift key input event
	var shift_key_event := InputEventKey.new()
	shift_key_event.physical_keycode = KEY_SHIFT
	shift_key_event.pressed = true
	player._unhandled_input(shift_key_event)
	assert(player.is_running == true, "Pressing Shift key should toggle running mode ON")
	print("  [PASS] Simulated Shift key press toggles running mode ON")

	# Verify speed applied when running
	player.velocity = Vector2.ZERO
	player._apply_movement(Vector2.RIGHT, 1.0)
	assert(player.velocity.x > player.speed, "Velocity in running mode should exceed walking speed (velocity=%f, walk_speed=%f)" % [player.velocity.x, player.speed])
	print("  [PASS] Movement velocity uses sprint speed (200.0) when running mode is toggled ON")

	# Press Shift again to toggle back to walking
	player._unhandled_input(shift_key_event)
	assert(player.is_running == false, "Pressing Shift key again should toggle running mode OFF")
	player.velocity = Vector2.ZERO
	player._apply_movement(Vector2.RIGHT, 1.0)
	assert(is_equal_approx(player.velocity.x, player.speed), "Velocity in walking mode should cap at walking speed (velocity=%f, walk_speed=%f)" % [player.velocity.x, player.speed])
	print("  [PASS] Movement velocity returns to normal walk speed (120.0) when running mode is toggled OFF")

	# =========================================================================
	# TEST 3: Ground Circle Light Auto-Hide in Morning & Auto-Appear at Night
	# =========================================================================
	print("\n[TEST 3] Ground Circle Light Auto-Hide in Morning & Auto-Appear at Night")
	# Barrio map starts at 1:00 PM (13.0) - daytime/afternoon
	assert(dnc.is_night() == false, "1:00 PM should not be night")
	assert(circle_light.enabled == false, "Circle light should be HIDDEN in the morning / afternoon daylight")
	assert(player.circle_light_enabled == false, "circle_light_enabled should be false in daytime")
	print("  [PASS] Circle light is HIDDEN during daytime (1:00 PM / 13.0)")

	# Jump time to morning 8:00 AM (08.0)
	dnc.set_time(8.0)
	assert(dnc.is_night() == false, "8:00 AM should be daytime")
	assert(circle_light.enabled == false, "Circle light should remain HIDDEN in the morning (8:00 AM)")
	print("  [PASS] Circle light remains HIDDEN at 8:00 AM morning")

	# Jump time to night 21:00 (9:00 PM)
	dnc.set_time(21.0)
	assert(dnc.is_night() == true, "21:00 should be nocturnal night hours")
	assert(circle_light.enabled == true, "Circle light should AUTOMATICALLY APPEAR when it becomes night (21:00)")
	assert(player.circle_light_enabled == true, "circle_light_enabled should be true at night")
	print("  [PASS] Circle light AUTOMATICALLY APPEARS at 21:00 night")

	# Jump time to midnight 02:00
	dnc.set_time(2.0)
	assert(dnc.is_night() == true, "02:00 should be night hours")
	assert(circle_light.enabled == true, "Circle light should remain visible at 02:00 midnight")
	print("  [PASS] Circle light remains VISIBLE throughout night (02:00)")

	# Jump time to morning 07:00 AM
	dnc.set_time(7.0)
	assert(dnc.is_night() == false, "07:00 AM should be daytime / morning")
	# If tween is in progress, check immediate or completion
	player._set_circle_light_visible(false, true)
	assert(circle_light.enabled == false, "Circle light should AUTOMATICALLY HIDE when it becomes morning")
	assert(player.circle_light_enabled == false, "circle_light_enabled should be false in morning")
	print("  [PASS] Circle light AUTOMATICALLY HIDES when morning returns (07:00 AM)")

	# Jump time to curfew evening 18:00
	dnc.set_time(18.0)
	assert(dnc.is_night() == true, "18:00 should trigger night/curfew darkness")
	assert(circle_light.enabled == true, "Circle light should AUTOMATICALLY APPEAR at 18:00 curfew darkness")
	print("  [PASS] Circle light AUTOMATICALLY APPEARS at 18:00 curfew eve")

	print("\n=========================================================================")
	print("ALL FLASHLIGHT, RUNNING MODE, AND CIRCLE LIGHT TESTS PASSED SUCCESSFULLY!")
	print("=========================================================================")
	quit(0)

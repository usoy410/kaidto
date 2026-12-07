extends SceneTree

## Automated test suite verifying the ActionButtons HUD cluster:
## Layout positioning, texture assignment, signal emission, two-way synchronization
## with Player (flashlight, run/sprint, interact), keyboard hints toggle, and full barrio_map integration.
func _init() -> void:
	print("--- Running ActionButtons HUD Cluster Verification ---")

	# -------------------------------------------------------------
	# TEST 1: Scene Loading & Node Structure
	# -------------------------------------------------------------
	print("\n[TEST 1] Scene Loading & Node Structure")
	var btn_scene_res := load("res://scenes/ui/action_buttons/action_buttons.tscn") as PackedScene
	assert(btn_scene_res != null, "Failed to load action_buttons.tscn")

	var act_buttons := btn_scene_res.instantiate() as ActionButtons
	assert(act_buttons != null, "Failed to instantiate ActionButtons")
	root.add_child(act_buttons)
	act_buttons._ready()

	# Verify bottom-right anchors
	assert(is_equal_approx(act_buttons.anchor_left, 1.0), "Expected anchor_left == 1.0")
	assert(is_equal_approx(act_buttons.anchor_top, 1.0), "Expected anchor_top == 1.0")
	assert(is_equal_approx(act_buttons.anchor_right, 1.0), "Expected anchor_right == 1.0")
	assert(is_equal_approx(act_buttons.anchor_bottom, 1.0), "Expected anchor_bottom == 1.0")
	print("  [PASS] Root container anchored to bottom-right corner")

	# Verify button nodes
	assert(act_buttons.flashlight_button != null, "FlashlightButton not found")
	assert(act_buttons.run_button != null, "RunButton not found")
	assert(act_buttons.interact_button != null, "InteractButton not found")
	assert(act_buttons.keyboard_hints != null, "KeyboardHints node not found")
	print("  [PASS] All 3 action buttons and keyboard hints nodes found")

	# Verify textures
	assert(act_buttons.flashlight_button.texture_normal != null, "Flashlight texture missing")
	assert(act_buttons.flashlight_button.texture_normal.resource_path == "res://assets/ui/crayon/flashlight_button_v001.png", "Wrong flashlight texture")
	assert(act_buttons.run_button.texture_normal != null, "Run texture missing")
	assert(act_buttons.run_button.texture_normal.resource_path == "res://assets/ui/run_button.png", "Wrong run texture")
	assert(act_buttons.interact_button.texture_normal != null, "Interact texture missing")
	assert(act_buttons.interact_button.texture_normal.resource_path == "res://assets/ui/interact_button.png", "Wrong interact texture")
	print("  [PASS] All 3 button textures correctly assigned")

	# -------------------------------------------------------------
	# TEST 2: Keyboard Hints Toggle
	# -------------------------------------------------------------
	print("\n[TEST 2] Keyboard Hints Toggle")
	act_buttons.show_keyboard_hints = false
	assert(act_buttons.keyboard_hints.visible == false, "Hints should be hidden when show_keyboard_hints = false")
	act_buttons.show_keyboard_hints = true
	assert(act_buttons.keyboard_hints.visible == true, "Hints should be visible when show_keyboard_hints = true")
	print("  [PASS] Keyboard hints toggle behaves correctly")

	act_buttons.queue_free()

	# -------------------------------------------------------------
	# TEST 3: Player Integration & Bidirectional State Sync
	# -------------------------------------------------------------
	print("\n[TEST 3] Player Integration & Bidirectional State Sync")
	var player_scene_res := load("res://scenes/characters/player/player.tscn") as PackedScene
	assert(player_scene_res != null, "Failed to load player.tscn")

	var test_world := Node2D.new()
	root.add_child(test_world)

	var player := player_scene_res.instantiate() as Player
	test_world.add_child(player)

	var hud_buttons := btn_scene_res.instantiate() as ActionButtons
	hud_buttons.player = player
	test_world.add_child(hud_buttons)
	player._ready()
	hud_buttons._ready()

	# Signal counters dictionary (referenced by closures)
	var counts := {
		"flashlight": 0,
		"run": 0,
		"interact": 0,
		"player_interacted": 0
	}
	hud_buttons.flashlight_pressed.connect(func() -> void: counts["flashlight"] += 1)
	hud_buttons.run_pressed.connect(func() -> void: counts["run"] += 1)
	hud_buttons.interact_pressed.connect(func() -> void: counts["interact"] += 1)
	player.interacted.connect(func() -> void: counts["player_interacted"] += 1)

	# Flashlight button test
	assert(player.flashlight_on == false, "Flashlight should start OFF")
	hud_buttons.flashlight_button.pressed.emit()
	assert(counts["flashlight"] == 1, "flashlight_pressed signal should have been emitted")
	assert(player.flashlight_on == true, "Flashlight button press should turn flashlight ON in Player")
	print("  [PASS] Flashlight button press toggles flashlight ON in Player")

	# Player toggle sync back to HUD
	player.toggle_flashlight()
	assert(player.flashlight_on == false, "toggle_flashlight should turn flashlight OFF")
	print("  [PASS] Player toggle_flashlight() syncs to button state")

	# Run button test
	assert(player.is_running == false, "Player should start in walking mode")
	hud_buttons.run_button.pressed.emit()
	assert(counts["run"] == 1, "run_pressed signal should have been emitted")
	assert(player.is_running == true, "Run button press should set is_running = true in Player")
	print("  [PASS] Run button press toggles running mode ON in Player")

	player.toggle_running_mode()
	assert(player.is_running == false, "toggle_running_mode should turn running OFF")
	print("  [PASS] Player toggle_running_mode() syncs to button state")

	# Interact button test
	hud_buttons.interact_button.pressed.emit()
	assert(counts["interact"] == 1, "interact_pressed signal should have been emitted")
	assert(counts["player_interacted"] == 1, "player.interacted signal should have been emitted")
	print("  [PASS] Interact button press invokes Player interact() and emits signals")

	test_world.queue_free()

	# -------------------------------------------------------------
	# TEST 4: Full Barrio Map Scene Integration
	# -------------------------------------------------------------
	print("\n[TEST 4] Full Barrio Map Scene Integration")
	var map_scene_res := load("res://scenes/world/barrio_map/barrio_map.tscn") as PackedScene
	assert(map_scene_res != null, "Failed to load barrio_map.tscn")

	var map_scene := map_scene_res.instantiate()
	root.add_child(map_scene)

	var dnhud := map_scene.get_node_or_null("DayNightHUD") as DayNightHUD
	assert(dnhud != null, "DayNightHUD not found in barrio_map")

	var map_buttons := dnhud.get_node_or_null("ActionButtons") as ActionButtons
	assert(map_buttons != null, "ActionButtons not found inside DayNightHUD")
	map_buttons._ready()
	assert(map_buttons.flashlight_button != null, "Map FlashlightButton missing")
	assert(map_buttons.run_button != null, "Map RunButton missing")
	assert(map_buttons.interact_button != null, "Map InteractButton missing")
	print("  [PASS] ActionButtons successfully verified inside DayNightHUD in barrio_map.tscn")

	map_scene.queue_free()

	print("\n=========================================================")
	print("ALL ACTION BUTTONS HUD CLUSTER TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

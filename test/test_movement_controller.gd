extends SceneTree

## Automated test suite verifying the MovementController:
## Layout positioning, single arrow texture rotation, analog stick dragging/clamping,
## direct arrow tap feedback, action dispatch, and player movement integration.

func _init() -> void:
	print("--- Running MovementController Hybrid Mobile Control Verification ---")

	# -------------------------------------------------------------
	# TEST 1: Scene Loading & Node Structure
	# -------------------------------------------------------------
	print("\n[TEST 1] Scene Loading & Node Structure")
	var scene_res := load("res://scenes/ui/movement_controller/movement_controller.tscn") as PackedScene
	assert(scene_res != null, "Failed to load movement_controller.tscn")

	var ctrl := scene_res.instantiate() as MovementController
	assert(ctrl != null, "Failed to instantiate MovementController")
	root.add_child(ctrl)
	ctrl._ready()

	# Verify bottom-left anchors
	assert(is_equal_approx(ctrl.anchor_top, 1.0), "Expected anchor_top == 1.0")
	assert(is_equal_approx(ctrl.anchor_bottom, 1.0), "Expected anchor_bottom == 1.0")
	print("  [PASS] Root container anchored to bottom-left corner")

	# Verify child nodes
	assert(ctrl.ring != null, "Ring node missing")
	assert(ctrl.knob != null, "Knob node missing")
	assert(ctrl.arrow_up != null, "ArrowUp node missing")
	assert(ctrl.arrow_right != null, "ArrowRight node missing")
	assert(ctrl.arrow_down != null, "ArrowDown node missing")
	assert(ctrl.arrow_left != null, "ArrowLeft node missing")
	print("  [PASS] All sub-components (Ring, Knob, 4 Arrows) found")

	# Verify all 4 arrows share the single arrow texture rotated 4 ways
	var arrow_tex_path: String = ctrl.arrow_up.texture.resource_path
	assert(ctrl.arrow_right.texture.resource_path == arrow_tex_path, "ArrowRight should share arrow texture")
	assert(ctrl.arrow_down.texture.resource_path == arrow_tex_path, "ArrowDown should share arrow texture")
	assert(ctrl.arrow_left.texture.resource_path == arrow_tex_path, "ArrowLeft should share arrow texture")
	assert(is_equal_approx(ctrl.arrow_up.rotation, 0.0), "ArrowUp rotation should be 0 deg")
	assert(is_equal_approx(ctrl.arrow_right.rotation, PI * 0.5), "ArrowRight rotation should be 90 deg")
	assert(is_equal_approx(ctrl.arrow_down.rotation, PI), "ArrowDown rotation should be 180 deg")
	assert(is_equal_approx(ctrl.arrow_left.rotation, PI * 1.5), "ArrowLeft rotation should be 270 deg")
	print("  [PASS] All 4 arrows share duplicated arrow texture with 0°, 90°, 180°, 270° rotations")

	# -------------------------------------------------------------
	# TEST 2: Analog Joystick Dragging & Clamping
	# -------------------------------------------------------------
	print("\n[TEST 2] Analog Joystick Dragging & Clamping")
	var center := ctrl.size * 0.5

	# Deadzone test
	ctrl._handle_touch(center + Vector2(3, 0), false)
	assert(ctrl.movement_vector == Vector2.ZERO, "Movement within deadzone should be Vector2.ZERO")
	print("  [PASS] Deadzone suppresses minor stick deviations")

	# Analog dragging right
	ctrl._handle_touch(center + Vector2(30, 0), false)
	assert(ctrl.movement_vector.x > 0.0, "Expected positive X movement")
	assert(ctrl.arrow_right.is_active == true, "ArrowRight should be highlighted")
	assert(ctrl.arrow_left.is_active == false, "ArrowLeft should be idle")
	print("  [PASS] Analog dragging right moves vector and highlights ArrowRight")

	# Max radius clamping
	ctrl._handle_touch(center + Vector2(100, 0), false)
	var knob_offset := (ctrl.knob.position + ctrl.knob.size * 0.5) - center
	assert(is_equal_approx(knob_offset.length(), ctrl.max_radius), "Knob distance must be clamped to max_radius")
	assert(is_equal_approx(ctrl.movement_vector.length(), 1.0), "Movement vector must be clamped to 1.0")
	print("  [PASS] Knob drag strictly clamped to max_radius")

	# Diagonal drag highlighting
	ctrl._handle_touch(center + Vector2(40, -40), false)
	assert(ctrl.arrow_up.is_active == true, "ArrowUp should be highlighted on diagonal UP-RIGHT")
	assert(ctrl.arrow_right.is_active == true, "ArrowRight should be highlighted on diagonal UP-RIGHT")
	print("  [PASS] Diagonal drag highlights both adjacent arrows")

	# Release
	ctrl._release_touch()
	assert(ctrl.movement_vector == Vector2.ZERO, "Vector must reset to ZERO on release")
	assert(ctrl.arrow_up.is_active == false, "ArrowUp should be deactivated on release")
	assert(ctrl.arrow_right.is_active == false, "ArrowRight should be deactivated on release")
	print("  [PASS] Release resets vector and clears highlights")

	# -------------------------------------------------------------
	# TEST 3: Direct Arrow Press (D-Pad Functionality)
	# -------------------------------------------------------------
	print("\n[TEST 3] Direct Arrow Press (D-Pad Functionality)")
	var signal_data := {"pressed": Vector2.ZERO, "released": Vector2.ZERO}
	ctrl.arrow_pressed.connect(func(d: Vector2) -> void: signal_data["pressed"] = d)
	ctrl.arrow_released.connect(func(d: Vector2) -> void: signal_data["released"] = d)

	# Tap UP arrow outside movement ring
	ctrl._handle_touch(center + Vector2(0, -70), true)
	assert(signal_data["pressed"] == Vector2.UP, "Expected arrow_pressed signal with Vector2.UP")
	assert(ctrl.movement_vector == Vector2.UP, "Movement vector should be Vector2.UP")
	assert(ctrl.arrow_up.is_active == true and ctrl.arrow_up.is_pressed == true, "ArrowUp should be active and pressed")
	print("  [PASS] Direct arrow tap sets cardinal vector and triggers tactile press")

	ctrl._release_touch()
	assert(signal_data["released"] == Vector2.UP, "Expected arrow_released signal with Vector2.UP")
	ctrl.queue_free()

	# -------------------------------------------------------------
	# TEST 4: Player Controller Integration
	# -------------------------------------------------------------
	print("\n[TEST 4] Player Controller Integration")
	var player_res := load("res://scenes/characters/player/player.tscn") as PackedScene
	assert(player_res != null, "Failed to load player.tscn")

	var world := Node2D.new()
	root.add_child(world)

	var player := player_res.instantiate() as Player
	world.add_child(player)
	player._ready()

	var joy := scene_res.instantiate() as MovementController
	joy.player = player
	world.add_child(joy)
	joy._ready()

	# Drive player via joystick vector
	joy.movement_vector = Vector2(0.8, 0.0)
	assert(player.touch_movement_vector == Vector2(0.8, 0.0), "Player touch_movement_vector must match joystick")

	# Verify player receives input vector and updates facing and velocity
	var move_input := player._get_movement_input()
	assert(move_input == Vector2(0.8, 0.0), "Player movement input must receive touch vector")
	player._update_facing_direction(move_input, 0.016)
	player._apply_movement(move_input, 0.016)
	assert(player.velocity.x > 0.0, "Player velocity should accelerate in positive X")
	assert(player.facing_direction == Player.FacingDirection.EAST, "Player facing direction should update to EAST")
	print("  [PASS] Virtual joystick vector drives Player movement and facing direction")

	# Release and verify deceleration
	joy.movement_vector = Vector2.ZERO
	assert(player.touch_movement_vector == Vector2.ZERO, "Player touch vector resets to ZERO")
	world.queue_free()

	# -------------------------------------------------------------
	# TEST 5: Full Barrio Map & DayNightHUD Integration
	# -------------------------------------------------------------
	print("\n[TEST 5] Full Barrio Map & DayNightHUD Integration")
	var map_res := load("res://scenes/world/barrio_map/barrio_map.tscn") as PackedScene
	assert(map_res != null, "Failed to load barrio_map.tscn")

	var map := map_res.instantiate()
	root.add_child(map)

	var hud := map.get_node_or_null("DayNightHUD") as DayNightHUD
	assert(hud != null, "DayNightHUD not found in barrio_map")

	var hud_joy := hud.get_node_or_null("MovementController") as MovementController
	assert(hud_joy != null, "MovementController not found in DayNightHUD")
	hud_joy._ready()
	assert(hud_joy.player != null, "MovementController should auto-discover Player in barrio_map")
	print("  [PASS] MovementController successfully verified inside DayNightHUD in barrio_map.tscn")

	map.queue_free()

	print("\n=========================================================")
	print("ALL MOVEMENT CONTROLLER TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

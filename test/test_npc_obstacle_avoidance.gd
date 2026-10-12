extends SceneTree

## Automated Headless Test Suite for NPC Obstacle Avoidance & Anti-Stuck Behavior
##
## Validates:
## 1. Whisker sensory awareness and obstacle deflection (Context Steering Lite).
## 2. Contact slide normal tangential projection.
## 3. Stuck watchdog timing (detection, recovery, and abandoned path bailout).
## 4. Clear wander target validation.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const PlaymateObstacleAvoider = preload("res://scenes/characters/npc/components/playmate_obstacle_avoider.gd")
const PlaymateSteeringNavigator = preload("res://scenes/characters/npc/components/playmate_steering_navigator.gd")


func _init() -> void:
	print("\n--- Running NPC Obstacle Avoidance & Anti-Stuck Verification ---\n")

	# Test 1: Instantiation & Baseline Component Setup
	var avoider := PlaymateObstacleAvoider.new()
	assert(avoider != null, "PlaymateObstacleAvoider should instantiate cleanly")
	assert(avoider.forward_whisker_length > 0.0, "Forward whisker length must be positive")
	assert(avoider.side_whisker_length > 0.0, "Side whisker length must be positive")
	assert(avoider.stuck_time_threshold > 0.0, "Stuck time threshold must be positive")
	print("[PASS] Test 1: PlaymateObstacleAvoider component initialization verified")

	# Test 2: Collision Normal Slide Redirection
	# When moving down-right into a vertical wall with normal Vector2.LEFT (-1, 0)
	var move_dir := Vector2(1.0, 1.0).normalized()
	var wall_normal := Vector2(-1.0, 0.0)

	# Simulate recording collision normal
	avoider._last_collision_normal = wall_normal
	var deflected := avoider.compute_steering_direction(Vector2.ZERO, move_dir, null)
	# Sliding into a vertical wall normal (-1, 0) should slide vertically along Y
	assert(deflected.x <= 0.01, "Sliding direction should eliminate forward penetration into normal")
	assert(deflected.y > 0.5, "Sliding direction should preserve tangential motion along the wall")
	print("[PASS] Test 2: Wall collision normal slide redirection verified")

	# Test 3: Stuck Watchdog Signal Emission & Recovery
	var navigator := PlaymateSteeringNavigator.new()
	var test_state := {
		"stuck_fired": false,
		"abandoned_fired": false,
		"stuck_pos": Vector2.ZERO
	}

	navigator.stuck_detected.connect(func(pos: Vector2, _norm: Vector2) -> void:
		test_state["stuck_fired"] = true
		test_state["stuck_pos"] = pos
	)
	navigator.stuck_abandoned.connect(func() -> void:
		test_state["abandoned_fired"] = true
	)

	# Move toward a distant point (1000, 0)
	navigator.move_to(Vector2(1000.0, 0.0))
	assert(navigator.has_target, "Navigator should have active target")

	# Simulate being trapped against a wall at pos (100, 100) for 1.0s (threshold is 0.65s)
	var simulated_stuck_pos := Vector2(100.0, 100.0)
	var dt := 0.1
	for i in 10: # 10 * 0.1s = 1.0s total stationary time
		var _res := navigator.process_navigation(simulated_stuck_pos, Vector2.ZERO, dt)

	assert(test_state["stuck_fired"], "Stuck watchdog should emit stuck_detected after threshold")
	assert(test_state["stuck_pos"] == simulated_stuck_pos, "Stuck position should match character position")
	assert(navigator.obstacle_avoider.is_stuck(), "Obstacle avoider is_stuck() should be true")
	print("[PASS] Test 3: Stuck watchdog detection signal verified")

	# Test 4: Stuck Abandonment Timeout
	# Simulate remaining trapped past abandon_time_threshold (1.3s total; run another 0.8s)
	for i in 8: # another 8 * 0.1s = 0.8s (total 1.8s)
		var _res := navigator.process_navigation(simulated_stuck_pos, Vector2.ZERO, dt)

	assert(test_state["abandoned_fired"], "Stuck watchdog should emit stuck_abandoned after abandon threshold")
	assert(not navigator.has_target, "Navigator should automatically cancel target on stuck abandonment")
	print("[PASS] Test 4: Blocked destination abandonment timeout verified")

	# Test 5: Playmate Node Integration & Collision Callback
	var world := Node2D.new()
	root.add_child(world)

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	var playmate: Playmate = playmate_scene.instantiate()
	world.add_child(playmate)
	playmate._ready()

	assert(playmate.has_signal("stuck_detected"), "Playmate must declare stuck_detected signal")
	assert(playmate.has_signal("stuck_abandoned"), "Playmate must declare stuck_abandoned signal")
	assert(playmate.navigator.obstacle_avoider != null, "Playmate navigator must have obstacle_avoider component")

	# Test clear wander target calculation fallback
	var clear_target := PlaymateObstacleAvoider.find_clear_wander_target(Vector2.ZERO, 30.0, 80.0, null)
	var target_dist := clear_target.length()
	assert(target_dist >= 29.0 and target_dist <= 81.0, "Clear wander target must lie within requested radius bounds")
	print("[PASS] Test 5: Playmate scene integration and clear wander target generator verified")

	# Cleanup
	playmate.queue_free()
	world.queue_free()

	print("\n=========================================================")
	print("ALL NPC OBSTACLE AVOIDANCE TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

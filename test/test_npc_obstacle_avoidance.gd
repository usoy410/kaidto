extends SceneTree

## Automated Headless Test Suite for NPC Obstacle Avoidance & Anti-Stuck Behavior
##
## Validates:
## 1. Whisker sensory awareness and obstacle deflection (Context Steering Lite).
## 2. Contact slide normal tangential projection.
## 3. Stuck watchdog timing (detection, recovery, and abandoned path bailout).
## 4. Clear wander target validation.
## 5. Playmate node integration.
## 6. Multi-whisker radar array geometry (11 forward rays + 2 lateral rays).
## 7. Context steering Interest and Danger resolution.
## 8. Dynamic steering states: Follow mode with standoff buffer.
## 9. Dynamic steering states: Flee mode threat evasion.
## 10. Whisker radar debug drawing data output.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const PlaymateObstacleAvoider = preload("res://scenes/characters/npc/components/playmate_obstacle_avoider.gd")
const PlaymateSteeringNavigator = preload("res://scenes/characters/npc/components/playmate_steering_navigator.gd")
const WhiskerRadar = preload("res://scenes/characters/npc/components/whisker_radar.gd")
const ContextSteerer = preload("res://scenes/characters/npc/components/context_steerer.gd")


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

	# Test 6: WhiskerRadar Multi-Beam Configuration
	var radar := WhiskerRadar.new()
	assert(radar.whisker_count == 11, "Default forward whisker count must be 11 (matching prototype)")
	var rays := radar._build_ray_configurations(Vector2.RIGHT)
	# 11 forward whiskers + 2 lateral whiskers = 13 total
	assert(rays.size() == 13, "Whisker radar must produce 13 beams (11 forward fan + 2 lateral)")
	var center_ray: Dictionary = rays[5] # Index 5 is center ray (0-indexed out of 11)
	assert(absf(center_ray["direction"].angle_to(Vector2.RIGHT)) < 0.05, "Center ray must point straight ahead")
	assert(center_ray["length"] >= radar.side_whisker_length, "Center whisker must be longer or equal to side whiskers")
	print("[PASS] Test 6: Multi-whisker radar array geometry verified")

	# Test 7: ContextSteerer Interest and Danger Evaluation
	var steerer := ContextSteerer.new()
	var test_radar_results: Array[Dictionary] = []
	for ray in rays:
		test_radar_results.append({
			"direction": ray["direction"],
			"length": ray["length"],
			"hit": false,
			"hit_point": ray["direction"] * ray["length"],
			"hit_normal": Vector2.ZERO,
			"danger": 0.0,
		})

	# Case A: Clear path straight ahead -> moves straight ahead
	var clear_dir := steerer.compute_context_direction(Vector2.RIGHT, test_radar_results, 0.016)
	assert(clear_dir.dot(Vector2.RIGHT) > 0.95, "Clear radar path should steer directly towards goal")

	# Case B: Direct forward ray and immediate left flank blocked by high danger
	test_radar_results[4]["danger"] = 0.95
	test_radar_results[5]["danger"] = 1.0 # center blocked!
	test_radar_results[6]["danger"] = 0.95
	steerer.reset()
	var deflected_dir := steerer.compute_context_direction(Vector2.RIGHT, test_radar_results, 0.016)
	assert(absf(deflected_dir.y) > 0.2, "Blocked forward path should deflect laterally around danger")
	print("[PASS] Test 7: Context steering Interest and Danger resolution verified")

	# Test 8: Dynamic Steering States - FOLLOW Mode & Standoff Buffer
	var follow_nav := PlaymateSteeringNavigator.new()
	var leader := Node2D.new()
	world.add_child(leader)
	leader.global_position = Vector2(100.0, 0.0)

	follow_nav.follow_target(leader, 50.0, false)
	assert(follow_nav.steering_mode == PlaymateSteeringNavigator.SteeringMode.FOLLOW, "Mode should be FOLLOW")
	assert(follow_nav.has_target, "Navigator should have active target")

	# At pos (0, 0), distance is 100 > standoff (50), should produce forward velocity
	var follow_res := follow_nav.process_navigation(Vector2.ZERO, Vector2.ZERO, 0.016, null)
	assert(follow_res["velocity"].x > 0.0, "Follow mode should move towards leader when outside standoff")

	# At pos (70, 0), distance is 30 <= standoff (50), should stop/decelerate
	var standoff_res := follow_nav.process_navigation(Vector2(70.0, 0.0), follow_res["velocity"], 0.016, null)
	assert(standoff_res["reached"] == true, "Follow mode should signal reached within standoff distance")
	assert(standoff_res["velocity"].length() < follow_res["velocity"].length(), "Follow mode should decelerate within standoff")
	print("[PASS] Test 8: Dynamic steering FOLLOW mode with standoff buffer verified")

	# Test 9: Dynamic Steering States - FLEE Mode
	var flee_nav := PlaymateSteeringNavigator.new()
	var threat_pos := Vector2(50.0, 50.0)
	var my_pos := Vector2(100.0, 50.0) # To the right of threat
	flee_nav.flee_from(threat_pos, true)
	assert(flee_nav.steering_mode == PlaymateSteeringNavigator.SteeringMode.FLEE, "Mode should be FLEE")
	assert(flee_nav.is_sprinting, "Flee mode should default to sprint")

	var flee_res := flee_nav.process_navigation(my_pos, Vector2.ZERO, 0.016, null)
	# Flee direction should move away from threat (to the right, +X)
	assert(flee_res["velocity"].x > 0.0, "Flee mode should move in repulsive direction away from threat")
	print("[PASS] Test 9: Dynamic steering FLEE mode verified")

	# Test 10: Whisker Radar Debug Output on Playmate
	playmate.debug_draw_whiskers = true
	assert(playmate.debug_draw_whiskers == true, "debug_draw_whiskers property must be toggleable")
	var debug_whiskers := playmate.navigator.obstacle_avoider.get_debug_whiskers()
	assert(debug_whiskers is Array, "Debug whiskers must return an Array of ray info")
	print("[PASS] Test 10: Whisker radar debug drawing data output verified")

	# Test 11: Speed-Adaptive Whisker Lookahead Scaling
	var slow_rays := radar._build_ray_configurations(Vector2.RIGHT, 0.85)
	var fast_rays := radar._build_ray_configurations(Vector2.RIGHT, 1.55)
	assert(fast_rays[5]["length"] > slow_rays[5]["length"] * 1.5, "Fast speed whiskers must scale forward lookahead significantly")
	print("[PASS] Test 11: Speed-adaptive whisker lookahead scaling verified")

	# Test 12: Narrow Corridor Squeeze Mode
	var corridor_rays: Array[Dictionary] = []
	for r in rays:
		corridor_rays.append({"direction": r["direction"], "length": r["length"], "hit": false, "danger": 0.0, "hit_normal": Vector2.ZERO})
	corridor_rays[2]["danger"] = 0.8; corridor_rays[3]["danger"] = 0.8
	corridor_rays[7]["danger"] = 0.8; corridor_rays[8]["danger"] = 0.8
	corridor_rays[5]["danger"] = 0.0 # Center ray wide open
	steerer.reset()
	var corridor_dir := steerer.compute_context_direction(Vector2.RIGHT, corridor_rays, 0.016)
	assert(corridor_dir.dot(Vector2.RIGHT) > 0.85, "Corridor squeeze mode should penetrate straight through narrow corridor")
	print("[PASS] Test 12: Narrow corridor squeeze mode penetration verified")

	# Test 13: Corner-Rounding & Apex Cutting
	var corner_rays: Array[Dictionary] = []
	for r in rays:
		corner_rays.append({"direction": r["direction"], "length": r["length"], "hit": false, "danger": 0.0, "hit_normal": Vector2.ZERO})
	corner_rays[7]["danger"] = 0.7; corner_rays[7]["hit"] = true; corner_rays[7]["hit_normal"] = Vector2.LEFT
	steerer.reset()
	var rounded_dir := steerer.compute_context_direction(Vector2.RIGHT, corner_rays, 0.016)
	assert(rounded_dir.length_squared() > 0.5, "Corner-rounding should produce valid non-zero move vector")
	print("[PASS] Test 13: Corner-rounding apex tangent cutting verified")

	# Test 14: Barkada Flocking Alignment & Cohesion
	var flock_leader := CharacterBody2D.new()
	world.add_child(flock_leader)
	flock_leader.velocity = Vector2(150.0, 0.0) # Leader running East
	var flock_force := PlaymateKidBehavior.get_barkada_flocking(playmate, flock_leader, [])
	assert(flock_force.x > 0.0, "Flocking force should align with moving leader velocity")
	print("[PASS] Test 14: Barkada flocking heading alignment verified")

	# Test 15: Taguan Seeker Lead Interception
	var seeker_ai := TaguanSeekerAI.new()
	var runner_pos := Vector2(200.0, 100.0)
	var runner_vel := Vector2(0.0, 200.0) # Running South
	var base_pos := Vector2(200.0, 400.0)
	var intercept := seeker_ai.calculate_lead_interception_point(Vector2.ZERO, runner_pos, runner_vel, base_pos)
	assert(intercept.y > runner_pos.y, "Seeker lead interception must aim ahead of runner toward base")
	print("[PASS] Test 15: Taguan Seeker predictive lead pursuit interception verified")

	# Test 16: Dynamic Follow Standoff Deceleration Easing Curve
	var ease_nav := PlaymateSteeringNavigator.new()
	var target_char := Node2D.new()
	world.add_child(target_char)
	target_char.global_position = Vector2(100.0, 0.0)
	ease_nav.follow_target(target_char, 50.0, false)
	# At full distance (100px away, outside slow_radius 85px), speed is full walk_speed (120)
	var full_vel := ease_nav.walk_speed * Vector2.RIGHT
	# Nearing standoff (55px away, inside slow_radius 85px with factor ~ 5/35 = 0.14 -> factor^2 = 0.02)
	# After navigating from pos (45.0, 0.0) where dist is 55.0, desired speed is heavily dampened
	var eased_res := ease_nav.process_navigation(Vector2(45.0, 0.0), full_vel, 0.1, null)
	assert(eased_res["velocity"].length() < full_vel.length() * 0.75, "Approaching follow standoff should smoothly ease and decelerate velocity")
	target_char.queue_free()
	print("[PASS] Test 16: Dynamic follow standoff deceleration easing curve verified")

	# Test 17: Footstep Sound-Cue Priority Exploration
	var sound_cue := Node2D.new()
	sound_cue.name = "FootstepCue1"
	sound_cue.add_to_group("footstep_cues")
	sound_cue.global_position = Vector2(150.0, 150.0)
	world.add_child(sound_cue)
	var static_bush := Node2D.new()
	static_bush.name = "Bush1"
	static_bush.add_to_group("bushes")
	static_bush.global_position = Vector2(80.0, 80.0)
	world.add_child(static_bush)
	var prioritized_prop := PlaymateKidBehavior.find_curiosity_prop(playmate, 300.0)
	assert(prioritized_prop == sound_cue, "Active footstep sound cues must be prioritized over static props")
	sound_cue.queue_free()
	static_bush.queue_free()
	print("[PASS] Test 17: Footstep sound-cue priority exploration scheduling verified")

	# Cleanup
	flock_leader.queue_free()
	leader.queue_free()
	playmate.queue_free()
	world.queue_free()

	print("\n=========================================================")
	print("ALL NPC OBSTACLE AVOIDANCE TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

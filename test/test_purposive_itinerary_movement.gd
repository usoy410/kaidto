extends SceneTree

## Automated Headless Test Suite for NPC Purposive Walking & Non-Reversing Itinerary (Project Kaidto)
##
## Validates:
## 1. Purposive itinerary progression: advances forward through a set of locations without doubling back.
## 2. Arrival dwell & lingering: pauses at destination with idle glances instead of turning back instantly.
## 3. Custom patrol locations: respects developer-specified waypoints via inspector or script.
## 4. Wide barrio village coverage: itineraries span across landmark houses/trees, eliminating small circle traps.
## 5. Non-reversal and history constraints: guarantees the NPC does not immediately return to previous spot.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const ItineraryPlannerScript = preload("res://scenes/characters/npc/components/playmate_itinerary_planner.gd")


func _init() -> void:
	print("\n--- Running NPC Purposive Itinerary & Movement Verification ---\n")

	# 1. Verify Itinerary Planner Non-Reversing Forward Progression
	var planner = ItineraryPlannerScript.new()
	var test_points: Array[Vector2] = [
		Vector2(100, 100),
		Vector2(300, 100),
		Vector2(300, 300),
		Vector2(100, 300)
	]
	planner.set_custom_itinerary(test_points)

	var p1 := planner.get_next_destination(Vector2(0, 0))
	var p2 := planner.get_next_destination(p1)
	var p3 := planner.get_next_destination(p2)
	var p4 := planner.get_next_destination(p3)
	var p5 := planner.get_next_destination(p4)

	assert(p1 == test_points[0], "First progression should move to point index 0")
	assert(p2 == test_points[1], "Second progression should advance to point index 1")
	assert(p3 == test_points[2], "Third progression should advance to point index 2")
	assert(p4 == test_points[3], "Fourth progression should advance to point index 3")
	assert(p5 == test_points[0], "Fifth progression should loop cleanly to point index 0")
	assert(p2 != p1 and p3 != p2 and p4 != p3, "Consecutive destinations must not reverse back to previous")
	print("[PASS] Test 1: Itinerary monotonic forward progression and loop verified")

	# 2. Verify Visited History Tracking
	planner.record_visit(Vector2(100, 100))
	assert(planner.is_recently_visited(Vector2(105, 102), 20.0) == true, "Location within tolerance should be identified as recently visited")
	assert(planner.is_recently_visited(Vector2(300, 300), 20.0) == false, "Unvisited location should not be flagged as recently visited")
	print("[PASS] Test 2: Visited history tracking and re-visit prevention verified")

	# 3. Verify Playmate Custom Patrol Locations Integration
	var world := Node2D.new()
	root.add_child(world)

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	assert(playmate_scene != null, "Failed to load playmate.tscn")
	var playmate: Playmate = playmate_scene.instantiate() as Playmate
	playmate.position = Vector2(0, 0)
	world.add_child(playmate)
	playmate._ready()

	playmate.patrol_locations = [Vector2(200, 0), Vector2(200, 200), Vector2(0, 200)]
	assert(playmate.wander_controller.patrol_locations.size() == 3, "Wander controller should receive custom patrol locations")

	playmate.wander_controller._pick_next_exploration_leg()
	assert(playmate.has_target == true, "Playmate should target first patrol point")
	assert(playmate.target_position == Vector2(200, 0), "Playmate should target Vector2(200, 0)")
	print("[PASS] Test 3: Playmate inspector custom patrol locations verified")

	# 4. Verify Arrival Dwell / Lingering State
	# Simulate playmate reaching its destination (navigator reaches target, has_target becomes false)
	playmate.stop_movement()
	assert(playmate.has_target == false, "Playmate has arrived at destination")

	# Run uninvited behavior frame: playmate should enter dwell state instead of immediately turning around
	playmate.wander_controller._process_uninvited_behavior(0.016)
	assert(playmate.wander_controller._is_dwelling == true, "Playmate should enter lingering/dwelling state upon arrival")
	assert(playmate.wander_controller._dwell_timer > 2.0, "Dwell timer should be initialized (3.0-5.5s) to linger at destination")
	assert(playmate.has_target == false, "Playmate must remain at rest during dwell instead of turning immediately")
	print("[PASS] Test 4: Arrival dwell and natural destination lingering verified")

	# 5. Verify Departure after Dwell Elapses
	# Advance time past dwell timer
	playmate.wander_controller._dwell_timer = 0.01
	playmate.wander_controller._process_uninvited_behavior(0.02)
	assert(playmate.wander_controller._is_dwelling == false, "Dwell state should exit after timer elapses")
	assert(playmate.has_target == true, "Playmate should begin walking to NEXT destination in set")
	assert(playmate.target_position == Vector2(200, 200), "Playmate should progress to next waypoint Vector2(200, 200)")
	print("[PASS] Test 5: Clean departure to next waypoint after dwell verified")

	# 6. Verify Wide Barrio Village Tour Coverage (Eliminating Small Circle Traps)
	var junjun_planner = ItineraryPlannerScript.new()
	var junjun_tour := junjun_planner._get_archetype_preset_tour("Jun-jun", 1)
	assert(junjun_tour.size() >= 5, "Jun-jun barrio tour should have at least 5 meaningful village waypoints")

	var max_travel_dist: float = 0.0
	for i in range(junjun_tour.size() - 1):
		var leg_dist := junjun_tour[i].distance_to(junjun_tour[i + 1])
		assert(leg_dist > 100.0, "Itinerary legs should span >100px across the village (found %.1f)" % leg_dist)
		max_travel_dist = maxf(max_travel_dist, leg_dist)

	assert(max_travel_dist > 250.0, "Barrio tour should traverse across village landmarks (>250px)")
	print("[PASS] Test 6: Wide barrio village coverage (>250px travel span) verified")

	# 7. Verify Curiosity Standoff Distance (Ensuring NPCs do not target collider centers)
	var KidBehaviorScript = preload("res://scenes/characters/npc/components/playmate_kid_behavior.gd")
	var rock_prop := Node2D.new()
	rock_prop.name = "Rock_CuriosityTest"
	rock_prop.position = Vector2(200, 200)
	rock_prop.add_to_group("curious_props")
	world.add_child(rock_prop)

	playmate.position = Vector2(100, 200)
	# Exercise the 65% curiosity branch deterministically instead of failing randomly.
	seed(1)
	var curiosity_triggered := KidBehaviorScript.trigger_curiosity_wander(playmate, playmate.position, [])
	assert(curiosity_triggered == true, "Curiosity wander should be triggered on nearby curious prop")
	assert(playmate.has_target == true, "Playmate should have target destination")
	# Standoff should keep destination 48px away from rock_prop center (200, 200), so dist ~ 48px
	var dist_to_rock := playmate.target_position.distance_to(rock_prop.position)
	assert(absf(dist_to_rock - 48.0) < 5.0, "Curiosity destination must maintain 48px standoff from prop (found %.1f)" % dist_to_rock)
	print("[PASS] Test 7: Curiosity 48px observation standoff offset verified")

	# 8. Verify Curiosity Arrival / Collision Pause & Departure
	playmate.wander_controller._is_inspecting_prop = true
	# Simulate arriving at destination (within 24px)
	playmate.position = playmate.target_position
	playmate.wander_controller._process_lingering_curiosity(0.016, playmate.position)
	assert(playmate.wander_controller._is_inspecting_prop == false, "Inspection state should complete upon reaching standoff arrival")
	assert(playmate.wander_controller._curiosity_pause_timer >= 2.0, "Curiosity pause timer should be activated (2.0-3.5s)")
	assert(playmate.has_target == false, "Movement should stop during curiosity observation pause")

	# Simulate pause timer elapsing: NPC finishes observing and departs on their way
	playmate.wander_controller._process_lingering_curiosity(3.6, playmate.position)
	assert(playmate.wander_controller._curiosity_pause_timer <= 0.0, "Curiosity pause timer should expire")
	assert(playmate.wander_controller._wander_timer > 3.0, "Wander timer should be reset for departure")
	print("[PASS] Test 8: Curiosity collision/arrival pause and departure verified")

	rock_prop.queue_free()
	world.queue_free()
	print("\n=========================================================")
	print("ALL PURPOSIVE ITINERARY & MOVEMENT TESTS PASSED!")
	print("=========================================================\n")
	quit(0)

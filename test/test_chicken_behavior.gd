extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func freeze(node: Node):
	node.set_physics_process(false)
	for child in node.get_children(): freeze(child)
func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await physics_frame
	await physics_frame
	freeze(map)
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	clock.set_time(13.0)
	var bird: BarrioResident = map.get_node("BarrioLife").residents[2]
	var brain := bird.chicken_behavior
	brain.rng.seed = 412
	var space := bird.get_world_2d().direct_space_state
	var goals := {}
	for i in 40:
		bird.route.clear()
		brain.plan_roam()
		check(not bird.route.is_empty(), "A safe random destination is available")
		if not bird.route.is_empty():
			var goal := bird.route[0]
			check(PlaymatePathPlanner.is_segment_clear(bird.global_position,goal,space), "Roam sweep clears world obstacles")
			goals[goal] = true
	check(goals.size() > 25, "Destinations vary beyond the former three-stop loop")
	var near_reactions := 0
	var rush_reactions := 0
	for rushing in [false,true]:
		brain.rng.seed = 120
		for i in 160:
			brain.stop_fleeing()
			brain.cooldown = 0.0
			if brain.try_startle(bird.position + Vector2(30,0),rushing):
				if rushing: rush_reactions += 1
				else: near_reactions += 1
	check(near_reactions > 0 and near_reactions < 100, "Nearby humans sometimes startle and sometimes do not")
	check(rush_reactions > near_reactions and rush_reactions < 160, "Running is more startling but not guaranteed")
	check(not brain.try_startle(bird.position,true), "Cooldown prevents immediate repeated reactions")
	brain.stop_fleeing()
	check(brain.escape_from(bird.position + Vector2(30,0),true), "Flutter escape finds a safe landing")
	var goal := bird.route[0]
	check(goal.distance_to(bird.position + Vector2(30,0)) > 30.0, "Escape travels away from human")
	check(PlaymatePathPlanner.is_segment_clear(bird.position,goal,space), "Flutter cannot pass through scenery")
	brain.scan_wait = 100.0
	brain.tick(brain.flight_duration * 0.5,false)
	bird._set_pose(true,Vector2.RIGHT)
	check(bird.sprite.animation == &"east_fly", "Airborne chicken plays wing-flap animation")
	check(bird.sprite.sprite_frames.get_frame_count(&"east_fly") >= 3, "Flight contains distinct wing poses")
	check(bird.sprite.position.y < -10.0 and brain.speed() > 26.0, "Flutter lifts the sprite and speeds up travel")
	bird.route.clear()
	brain.tick(0.1,false)
	check(bird.sprite.position.y == 0.0 and bird.sprite.rotation == 0.0 and not brain.fleeing, "Landing resets all visual transforms")
	bird._set_pose(false)
	check(bird.sprite.animation == &"east_peck", "Landing returns to ground animation")
	# A stationary nearby player gets a single chance, not another roll every scan.
	var player = map.get_node("Player")
	player.position = bird.position + Vector2(20,0)
	player.velocity = Vector2.ZERO
	brain.encounters.clear()
	brain.cooldown = 0.0
	brain.scan_wait = 0.0
	brain.tick(0.25,false)
	check(brain.encounters.has(player.get_instance_id()), "Nearby player encounter is recorded")
	brain.stop_fleeing()
	brain.cooldown = 0.0
	var rng_state := brain.rng.state
	brain.tick(0.25,false)
	check(brain.rng.state == rng_state, "Lingering person is not rerolled")
	player.position += Vector2(400,0)
	brain.tick(0.25,false)
	check(not brain.encounters.has(player.get_instance_id()), "Leaving resets encounter eligibility")
	player.position = bird.position + Vector2(80,0)
	player.velocity = Vector2(-120,0)
	brain.cooldown = 0.0
	brain.tick(0.25,false)
	check(not brain.encounters.has(player.get_instance_id()), "Normal walking does not count as a distant rush")
	player.velocity = Vector2(-200,0)
	brain.tick(0.25,false)
	check(brain.encounters.get(player.get_instance_id(),0) == 2, "Running toward the chicken triggers the wider encounter radius")
	brain.stop_fleeing()
	var wall := StaticBody2D.new()
	wall.position = bird.position
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(300,300)
	collision.shape = shape
	wall.add_child(collision)
	map.add_child(wall)
	await physics_frame
	await physics_frame
	check(not brain.escape_from(bird.position + Vector2(30,0),true), "A blocked chicken cannot flutter through solid obstacles")
	wall.free()
	clock.set_time(21.0)
	check(not brain.try_startle(bird.position,true), "Roosting chickens keep their night rest")
	map.free()
	await process_frame
	print("CHICKEN BEHAVIOR: ",failures," failures; near=",near_reactions," running=",rush_reactions)
	quit(1 if failures else 0)

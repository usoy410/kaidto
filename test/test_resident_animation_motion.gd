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
	var residents: Array = map.get_node("BarrioLife").residents
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	check(residents.size() == 6, "Two adults, three chickens, and Lino spawn")
	for resident in residents:
		if resident.chicken: resident.chicken_behavior.rng.seed = 100 + residents.find(resident)
		var frames: SpriteFrames = resident.sprite.sprite_frames
		for animation in frames.get_animation_names():
			for index in frames.get_frame_count(animation):
				var texture := frames.get_frame_texture(animation,index)
				var expected := (Vector2(64,64) if animation == &"east_fly" else Vector2(48,40)) if resident.chicken else Vector2(96,128)
				check(texture.get_size() == expected, "Consistent frame dimensions")
				var image := texture.get_image()
				if image.is_compressed(): image.decompress()
				var box := image.get_used_rect()
				check(box.position.x > 0 and box.position.y > 0 and box.end.x < expected.x and box.end.y < expected.y, "Complete head and feet inside frame")
	for hour in [13.0,18.0]:
		clock.set_time(hour)
		var travelled := {}
		var walk_frames := {}
		var pecked := {}
		for resident in residents:
			resident.global_position = resident.home
			resident.route.clear()
			resident.pause = resident.routine_offset
			travelled[resident] = 0.0
			walk_frames[resident] = {}
			pecked[resident] = false
		for tick in 1200:
			for resident in residents:
				var previous: Vector2 = resident.position
				resident._physics_process(1.0/60.0)
				travelled[resident] += previous.distance_to(resident.position)
				if String(resident.sprite.animation).ends_with("walk"):
					walk_frames[resident][resident.sprite.frame] = true
				if resident.sprite.animation == &"east_peck": pecked[resident] = true
			await physics_frame
		for resident in residents:
			check(travelled[resident] > 35.0, str(resident.name) + " roams at " + str(hour))
			check(walk_frames[resident].size() > 1, str(resident.name) + " advances walking frames")
			if resident.chicken: check(pecked[resident], "Chickens peck between walks")
		print("[PASS] Movement and animated strides checked at ",hour)
	var adult: BarrioResident = residents[0]
	adult.greet()
	var at := adult.position
	adult._physics_process(0.1)
	check(adult.position == at and String(adult.sprite.animation).ends_with("idle"), "Greeting pauses travel and walking animation")
	adult.speaking = 0.0
	clock.set_time(20.5)
	for tick in 2400:
		for resident in residents: resident._physics_process(1.0/60.0)
		await physics_frame
	for resident in residents:
		check(resident.global_position.distance_to(resident.home) < 2.0, str(resident.name) + " reaches home after warning")
		check(not String(resident.sprite.animation).ends_with("walk"), "Residents stop walking at home")
	# A temporary blocked home must not strand the resident forever.
	var bird: BarrioResident = residents[2]
	bird.global_position = bird.home + Vector2(0,80)
	bird.route.clear()
	bird.pause = 0.0
	var wall := StaticBody2D.new()
	wall.position = bird.home
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40,40)
	collision.shape = shape
	wall.add_child(collision)
	map.add_child(wall)
	await physics_frame
	await physics_frame
	bird._physics_process(0.1)
	check(bird.route.is_empty(), "Blocked home waits for a safe route")
	wall.free()
	await physics_frame
	await physics_frame
	for tick in 600:
		bird._physics_process(1.0/60.0)
		await physics_frame
	check(bird.global_position.distance_to(bird.home) < 2.0, "Blocked return retries after obstacle clears")
	map.free()
	await process_frame
	print("RESIDENT ANIMATION AND MOTION: ", failures, " failures")
	quit(1 if failures else 0)

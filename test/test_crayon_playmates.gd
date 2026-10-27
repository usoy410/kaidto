extends SceneTree

func _init():
	call_deferred("run")

func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	var kids = map.get_node("Playmates").get_children()
	assert(kids.size() == 4, "Four distinct village playmates including both twins")
	var art: Array[SpriteFrames] = []
	for kid in kids:
		kid.set_physics_process(false)
		kid.wander_controller.set_physics_process(false)
		var frames: SpriteFrames = kid.animated_sprite.sprite_frames
		assert(not art.has(frames), "Each kid needs their own character art")
		art.append(frames)
		assert(kid.animated_sprite.modulate == Color.WHITE, "Preserve drawn colors")
		assert(kid.animated_sprite.offset == Vector2(0, -52), "Match player foot anchor")
		for direction in ["north", "south", "east", "west"]:
			assert(frames.get_frame_count(direction + "_idle") == 1)
			assert(frames.get_frame_count(direction + "_walk") == 4)
			assert(frames.get_frame_texture(direction + "_idle", 0).get_size() == Vector2(128, 128))
		for direction in range(8):
			kid.facing_direction = direction
			kid.velocity = Vector2(40, 30)
			kid._update_animation()
			assert(String(kid.animated_sprite.animation).ends_with("_walk"), "Diagonal navigation uses cardinal art fallback")
	var carlo = map.get_node("Playmates/Carlo")
	var carla = map.get_node("Playmates/Carla")
	assert(carla.playmate_name == "Carla")
	assert(carla.wander_controller.assigned_house == carlo.wander_controller.assigned_house, "Twins share a home")
	assert(carla.global_position.distance_to(carlo.global_position) >= 35, "Twins spawn without overlapping")
	await physics_frame
	await physics_frame
	assert(PlaymatePathPlanner.is_walkable(carla.global_position, map.get_world_2d().direct_space_state), "Carla starts outside obstacles")
	map.get_node("DayNightCycle").set_time(19.0)
	carla.interactor.interact(map.get_node("Player"))
	assert(carla.is_invited, "New twin can join the barkada")
	map.free()
	print("ALL CRAYON PLAYMATE TESTS PASSED")
	quit()

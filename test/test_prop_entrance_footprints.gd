extends SceneTree

func _init():
	call_deferred("run")

func settle():
	await physics_frame
	await physics_frame
	await create_timer(0.25).timeout

func run():
	var world = Node2D.new()
	root.add_child(world)
	var player = load("res://scenes/characters/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	for kind in ["nipa", "timber", "bungalow", "amakan"]:
		var house = load("res://scenes/objects/house/house_" + kind + ".tscn").instantiate()
		world.add_child(house)
		player.global_position = house.get_front_door_position()
		await settle()
		assert(PlaymatePathPlanner.is_walkable(player.global_position, world.get_world_2d().direct_space_state), "Door landing must be clear: " + kind)
		var contact = player.move_and_collide(Vector2(0, -90))
		assert(contact != null, "Entrance steps must block movement: " + kind)
		assert(contact.get_collider_shape().name == "StepsCollision", "Stop at stairs before foundation: " + kind)
		assert(player.global_position.y >= house.global_position.y, "Feet must remain in front at stairs: " + kind)
		await settle()
		assert(not house.occlusion_area.is_occluded, "Front contact must not fade house: " + kind)
		assert(is_equal_approx(house.sprite.modulate.a, 1.0))
		player.global_position = Vector2(0, -180)
		await settle()
		assert(house.occlusion_area.is_occluded, "Behind house must still fade: " + kind)
		house.free()
	var tree = load("res://scenes/objects/trees/tree_large.tscn").instantiate()
	world.add_child(tree)
	tree.occlusion_area.monitoring = false
	player.position = Vector2(0, 1)
	tree.occlusion_area._on_body_entered(player)
	await settle()
	assert(not tree.occlusion_area.is_occluded)
	player.position.y = -1
	await settle()
	assert(tree.occlusion_area.is_occluded, "Depth updates without a new area entry")
	player.position.y = 1
	await settle()
	assert(not tree.occlusion_area.is_occluded, "Crossing in front restores opacity")
	assert(tree.sprite.offset == Vector2(0, -192), "Roots align with sorting origin")
	world.free()
	print("ALL PROP ENTRANCE FOOTPRINT TESTS PASSED")
	quit()

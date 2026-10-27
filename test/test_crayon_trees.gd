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
	for kind in ["old_narra", "coconut_tree"]:
		var tree = load("res://scenes/objects/trees/" + kind + ".tscn").instantiate()
		world.add_child(tree)
		player.position = Vector2(0, 60)
		await settle()
		var state = world.get_world_2d().direct_space_state
		assert(not PlaymatePathPlanner.is_walkable(Vector2(0, -18), state), "Trunk blocks walking")
		assert(PlaymatePathPlanner.is_walkable(Vector2(0, 28), state), "Base landing stays clear")
		assert(PlaymatePathPlanner.is_walkable(Vector2(0, -200), state), "Canopy does not block movement")
		assert(tree.light_occluder.occluder.polygon == tree.collision_shape.shape.points, "Shadow follows trunk only")
		player.position = Vector2(0, -200)
		await settle()
		assert(tree.occlusion_area.is_occluded, "Character behind leaves triggers fading")
		assert(is_equal_approx(tree.sprite.modulate.a, 0.45), "Canopy fades to reveal character")
		player.position = Vector2(0, 60)
		await settle()
		assert(not tree.occlusion_area.is_occluded)
		assert(is_equal_approx(tree.sprite.modulate.a, 1.0), "Canopy restores in front")
		tree.free()
	world.free()
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	assert(map.get_node("Props/TreeLarge1").global_position == map.get_node("Props/TaguanBaseSpot1").global_position, "Narra and Taguan base remain aligned")
	assert(map.get_node("Props/TreeLarge1").scene_file_path.ends_with("old_narra.tscn"))
	map.free()
	print("ALL CRAYON TREE TESTS PASSED")
	quit()

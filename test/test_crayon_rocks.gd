extends SceneTree

func _init():
	call_deferred("run")

func run():
	var world = Node2D.new()
	root.add_child(world)
	var rocks: Array[RockProp] = []
	for path in ["rock", "rock_angular", "rock_cluster"]:
		var rock: RockProp = load("res://scenes/objects/rocks/" + path + ".tscn").instantiate()
		rock.position.x = rocks.size() * 200
		world.add_child(rock)
		rocks.append(rock)
	await physics_frame
	await physics_frame
	var state = world.get_world_2d().direct_space_state
	for rock in rocks:
		var center = rock.global_position + Vector2(0, -12)
		assert(not PlaymatePathPlanner.is_walkable(center, state), "Rock footprint blocks walking")
		assert(PlaymatePathPlanner.is_walkable(rock.global_position + Vector2(0, 30), state), "Ground in front of rock remains walkable")
		var ray = PhysicsRayQueryParameters2D.create(center - Vector2(60, 0), center + Vector2(60, 0), 1)
		assert(not state.intersect_ray(ray).is_empty(), "Rock blocks seeker line of sight")
		assert(rock.light_occluder.occluder.polygon == rock.collision_shape.shape.points, "Flashlight shadow follows rock footprint")
		assert(rock.sprite.texture.get_size() == Vector2(96, 64), "Use compact transparent rock export")
	world.free()
	print("ALL CRAYON ROCK TESTS PASSED")
	quit()

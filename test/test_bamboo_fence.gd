extends SceneTree

func _init(): call_deferred("run")
func run():
	var world = Node2D.new()
	root.add_child(world)
	var fence = load("res://scenes/objects/fences/bamboo_fence.tscn").instantiate()
	world.add_child(fence)
	await physics_frame
	await physics_frame
	var space = world.get_world_2d().direct_space_state
	assert(not PlaymatePathPlanner.is_walkable(Vector2(-38, -28), space), "Fence ground strip blocks walking")
	assert(PlaymatePathPlanner.is_walkable(Vector2(-38, 12), space), "Front path stays clear")
	assert(PlaymatePathPlanner.is_walkable(Vector2(-38, -68), space), "Artwork above the strip does not block walking")
	var ray = PhysicsRayQueryParameters2D.create(Vector2(-38, 12), Vector2(-38, -68), 1)
	assert(not space.intersect_ray(ray).is_empty(), "Fence provides line-of-sight cover")
	assert(fence.get_node("CollisionShape2D").shape.points == fence.get_node("LightOccluder2D").occluder.polygon)
	assert(fence.get_node("Sprite2D").texture.get_size() == Vector2(160, 144))
	world.free()
	print("ALL BAMBOO FENCE TESTS PASSED")
	quit()

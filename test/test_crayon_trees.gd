extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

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
		check(not PlaymatePathPlanner.is_walkable(Vector2(0, -18), state), "Trunk blocks walking")
		check(PlaymatePathPlanner.is_walkable(Vector2(0, 28), state), "Base landing stays clear")
		check(PlaymatePathPlanner.is_walkable(Vector2(0, -200), state), "Canopy does not block movement")
		var occluder: LightOccluder2D = tree.light_occluder
		var polygon := occluder.occluder.polygon
		var trunk_point := occluder.to_local(tree.to_global(Vector2(0, -30)))
		var canopy_point := occluder.to_local(tree.to_global(Vector2(0, -200)))
		check(Geometry2D.is_point_in_polygon(trunk_point, polygon), "Shadow covers the trunk at ground level")
		check(not Geometry2D.is_point_in_polygon(canopy_point, polygon), "Canopy does not cast a ground shadow")
		player.position = Vector2(0, -200)
		await settle()
		check(tree.occlusion_area.is_occluded, "Character behind leaves triggers fading")
		check(is_equal_approx(tree.sprite.modulate.a, 0.45), "Canopy fades to reveal character")
		player.position = Vector2(0, 60)
		await settle()
		check(not tree.occlusion_area.is_occluded, "Character in front clears canopy occlusion")
		check(is_equal_approx(tree.sprite.modulate.a, 1.0), "Canopy restores in front")
		tree.free()
	world.free()
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	check(map.get_node("Props/TreeLarge1").global_position == map.get_node("Props/TaguanBaseSpot1").global_position, "Narra and Taguan base remain aligned")
	check(map.get_node("Props/TreeLarge1").scene_file_path.ends_with("old_narra.tscn"), "Taguan landmark uses the old narra scene")
	map.free()
	if failures == 0: print("ALL CRAYON TREE TESTS PASSED")
	quit(int(failures > 0))

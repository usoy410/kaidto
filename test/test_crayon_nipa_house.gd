extends SceneTree

## Verify visible-door access, physical foundation blocking and real roof overlaps.
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _settle() -> void:
	for frame in 20:
		await physics_frame

func _run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var house: House = load("res://scenes/objects/house/house_nipa.tscn").instantiate()
	world.add_child(house)
	var player: Player = load("res://scenes/characters/player/player.tscn").instantiate()
	player.position = Vector2(-104, 100)
	world.add_child(player)
	player.set_physics_process(false)
	await _settle()
	var state := world.get_world_2d().direct_space_state
	var door := house.get_front_door_position()
	_check(PlaymatePathPlanner.is_walkable(door, state), "Door must have body clearance")
	_check(not PlaymatePathPlanner.is_walkable(Vector2(5, -75), state), "Raised floor must block walking")
	player.position = door
	_check(player.test_move(player.transform, Vector2(0, -100)), "Walking past stairs must meet the foundation")
	var ray := PhysicsRayQueryParameters2D.create(Vector2(-220, -75), Vector2(220, -75), 1)
	_check(not state.intersect_ray(ray).is_empty(), "Foundation must block seeker line of sight")
	print("PASS: door clearance, foundation collision and line-of-sight blocking")
	player.position = Vector2(0, -260)
	await _settle()
	_check(house.occlusion_area.is_occluded, "Real roof overlap must trigger fading")
	_check(is_equal_approx(house.sprite.modulate.a, 0.45), "Roof fades behind player")
	player.position = door
	await _settle()
	_check(not house.occlusion_area.is_occluded, "Doorway must be outside roof fade area")
	_check(is_equal_approx(house.sprite.modulate.a, 1.0), "Roof restores at doorway")
	print("PASS: physics roof entry/exit fades and restores the house")
	world.free()
	await physics_frame
	var map: Node2D = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	var map_player: Player = map.get_node("Player")
	map_player.set_physics_process(false)
	await _settle()
	state = map.get_world_2d().direct_space_state
	for name in ["House", "House4"]:
		var placed_house: House = map.get_node(name)
		var entry := placed_house.get_front_door_position()
		_check(PlaymatePathPlanner.is_walkable(entry, state), name + " entry must be clear in barrio")
		var route := PlaymatePathPlanner.find_path(map_player.global_position, entry, state)
		_check(not route.is_empty(), name + " must be reachable from player spawn")
	var kid: Playmate = map.get_node("Playmates/Junjun")
	kid.get_node("PlaymateWanderController").set_physics_process(false)
	var home: House = map.get_node("House")
	kid.global_position = home.get_front_door_position() + Vector2(-140, 100)
	kid.move_to(home.get_front_door_position(), false)
	for frame in 400:
		await physics_frame
		if not kid.has_target: break
	_check(kid.global_position.distance_to(home.get_front_door_position()) < 12, "Jun-jun must physically reach his steps")
	print("PASS: both map doors reachable and Jun-jun walks to his visible entrance")
	map.free()
	if failures == 0: print("ALL CRAYON NIPA HOUSE TESTS PASSED")
	quit(1 if failures else 0)

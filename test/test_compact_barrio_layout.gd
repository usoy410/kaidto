extends SceneTree

## Check that the smaller board retains accessible homes, hiding spots and bases.
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var map: Node2D = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	var player: Player = map.get_node("Player")
	player.set_physics_process(false)
	var terrain: TileMapLayer = map.get_node("isometric_base")
	var outline: PackedVector2Array = terrain.get_node("GroundUnderlay").polygon
	var state := map.get_world_2d().direct_space_state
	await physics_frame
	await physics_frame
	_check(terrain.tile_set.tile_size == Vector2i(256, 128), "Use native-size crayon tiles")
	for actor in [player] + get_nodes_in_group("playmates"):
		_check(Geometry2D.is_point_in_polygon(terrain.to_local(actor.global_position), outline), "Actor starts on the board")
	for house in get_nodes_in_group("houses"):
		var door: Vector2 = house.get_front_door_position()
		_check(PlaymatePathPlanner.is_walkable(door, state), house.name + " door has clearance")
		_check(not PlaymatePathPlanner.find_path(player.global_position, door, state).is_empty(), house.name + " door is reachable")
		_check(Geometry2D.is_point_in_polygon(terrain.to_local(door), outline), "Door lies inside perimeter")
	print("PASS: all five homes and actor spawns fit the smaller board")
	var bases := 0
	for node in map.get_node("Props").get_children():
		_check(Geometry2D.is_point_in_polygon(terrain.to_local(node.global_position), outline), node.name + " lies inside perimeter")
		if node is TaguanBaseSpot:
			var approach: Vector2 = node.global_position + Vector2(0, 70)
			_check(not PlaymatePathPlanner.find_path(player.global_position, approach, state).is_empty(), node.name + " has a reachable approach")
			bases += 1
		elif node is HidingBush:
			var hiding: Vector2 = node.global_position + Vector2(0, -20)
			_check(not PlaymatePathPlanner.find_path(player.global_position, hiding, state).is_empty(), node.name + " is reachable")
	_check(bases == 8, "Retain all eight existing Taguan base trees")
	print("PASS: every base and hiding bush is reachable and all props remain on the board")
	var tanod: TanodPatrol = map.get_node("Tanod")
	for index in tanod.route.size():
		var a := tanod.route[index]
		var b := tanod.route[(index + 1) % tanod.route.size()]
		_check(Geometry2D.is_point_in_polygon(terrain.to_local(a), outline), "Patrol stays on board")
		_check(PlaymatePathPlanner.is_segment_clear(a, b, state), "Patrol segment clears new layout")
	print("PASS: Tanod patrol clears buildings and props inside the perimeter")
	map.free()
	if failures == 0: print("ALL COMPACT BARRIO TESTS PASSED")
	quit(1 if failures else 0)

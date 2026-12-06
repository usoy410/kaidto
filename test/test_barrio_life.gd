extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	clock.set_time(13.0)
	await process_frame
	await physics_frame
	await physics_frame
	var life = map.get_node("BarrioLife")
	check(life.residents.size() == 6, "Two adults, three chickens, and Lino")
	var space: PhysicsDirectSpaceState2D = map.get_world_2d().direct_space_state
	for resident in life.residents:
		resident.set_physics_process(false)
		check(not resident.is_in_group("playmates"), "Residents never join Taguan")
		check(not resident is CollisionObject2D, "Residents never block escape routes")
		check(PlaymatePathPlanner.is_walkable(resident.home, space), resident.name + " home is clear")
		var previous: Vector2 = resident.home
		for stop in resident.stops:
			check(not PlaymatePathPlanner.find_path(previous, stop, space).is_empty(), resident.name + " reachable stop " + str(stop))
			previous = stop
	var adult: BarrioResident = life.residents[0]
	adult.greet()
	check(adult.speaking > 0.0 and adult.bubble.text.contains("hapon"), "Day greeting")
	clock.set_time(21.0)
	adult.greet()
	check(adult.bubble.text.contains("Gabi"), "Night greeting")
	adult.speaking = 0.0
	adult.position += Vector2(20, 20)
	adult._physics_process(0.1)
	check(adult.was_resting and not adult.route.is_empty(), "Night sends resident home")
	var coordinator = map.get_node("TaguanMatchCoordinator")
	coordinator.phase = 3
	life._process(0.0)
	check(life.selected == null, "No greetings steal Taguan interaction")
	var border = map.get_node("BarrioBorder")
	check(border.forest.z_index + border.z_index > map.get_node("isometric_base").z_index, "Forest sprites draw above ground instead of being clipped")
	for sprite in border.forest.get_children():
		if not sprite.has_meta("outward"): continue
		var outward: Vector2 = sprite.get_meta("outward")
		if outward.y <= 0: continue
		var edge: Vector2 = sprite.get_meta("border_point")
		var rect: Rect2 = sprite.get_rect()
		for corner in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
			check((sprite.position + Vector2(corner * sprite.scale) - edge).dot(outward) >= 19.0, "Complete lower canopy stays outside playable ground")
	check(border.find_children("*", "Area2D", true, false).is_empty(), "Forest decoration never creates hiding/base areas")
	check(border.find_children("*", "CollisionObject2D", true, false).is_empty(), "Existing perimeter remains authoritative")
	map.free()
	await process_frame
	print("BARRIO LIFE: ", failures, " failures")
	quit(1 if failures else 0)

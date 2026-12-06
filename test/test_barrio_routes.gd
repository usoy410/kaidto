extends SceneTree
const LOOP = VillagePaths.LOOP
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
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState2D = map.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 48.0
	query.shape = shape
	query.collision_mask = 1
	for i in LOOP.size() - 1:
		query.transform.origin = LOOP[i]
		query.motion = LOOP[i + 1] - LOOP[i]
		check(space.intersect_shape(query).is_empty() and space.cast_motion(query)[0] >= 0.999, "Main loop has 96px clearance: " + str(i))
	shape.radius = 32.0
	var trail := VillagePaths.COURT_TRAIL
	for i in trail.size() - 1:
		query.transform.origin = trail[i]
		query.motion = trail[i + 1] - trail[i]
		check(space.intersect_shape(query).is_empty() and space.cast_motion(query)[0] >= 0.999, "North court trail has 64px clearance: " + str(i))
	var approaches := {"House": Vector2(680, 220), "House2": Vector2(-230, -40), "House3": Vector2(650, -60), "House4": Vector2(-230, 115), "House5": Vector2(-230, -40)}
	for house_name in approaches:
		var house: House = map.get_node(house_name)
		query.transform.origin = house.get_front_door_position() + Vector2(0, 36)
		query.motion = Vector2(approaches[house_name]) - query.transform.origin
		check(space.intersect_shape(query).is_empty() and space.cast_motion(query)[0] >= 0.999, "Secondary lane has 64px clearance: " + house_name)
	var border = map.get_node("BarrioBorder")
	for i in border.outline.size() - 1:
		var a: Vector2 = border.outline[i]
		var b: Vector2 = border.outline[i + 1]
		var normal := (b - a).orthogonal().normalized()
		var midpoint := (a + b) * 0.5
		var ray := PhysicsRayQueryParameters2D.create(midpoint - normal * 30.0, midpoint + normal * 30.0, 1)
		check(not space.intersect_ray(ray).is_empty(), "Forest / creek edge remains impassable")
	map.free()
	await process_frame
	print("BARRIO ROUTES: ", failures, " failures")
	quit(1 if failures else 0)

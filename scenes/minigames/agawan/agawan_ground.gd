extends RefCounted
## Shared rock footprints for drawing, collision, tag visibility and AI routes.

const ROCKS := [Vector2(355, 176), Vector2(485, 315), Vector2(625, 203)]
const ROCK_RADIUS := 27.0
const RUNNER_RADIUS := 10.0
const CLEARANCE := ROCK_RADIUS + RUNNER_RADIUS

var routes := AStar2D.new()
var waypoint_count: int

func _init() -> void:
	for rock: Vector2 in ROCKS:
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			routes.add_point(routes.get_available_point_id(), rock + corner * (CLEARANCE + 6.0))
	waypoint_count = routes.get_point_count()
	for a in waypoint_count:
		for b in range(a):
			if clear(routes.get_point_position(a), routes.get_point_position(b)):
				routes.connect_points(a, b)

static func clear(from: Vector2, to: Vector2, clearance := CLEARANCE) -> bool:
	for rock: Vector2 in ROCKS:
		var closest := Geometry2D.get_closest_point_to_segment(rock, from, to)
		if closest.distance_squared_to(rock) < clearance * clearance:
			return false
	return true

static func move(from: Vector2, to: Vector2) -> Vector2:
	if clear(from, to): return to
	var across := Vector2(to.x, from.y)
	if clear(from, across) and not from.is_equal_approx(across): return across
	var down := Vector2(from.x, to.y)
	return down if clear(from, down) else from

func next_waypoint(from: Vector2, target: Vector2) -> Vector2:
	# A stationary defender may chase a runner around the same rock it hides behind.
	if clear(from, target): return target
	var start_id := waypoint_count
	var target_id := start_id + 1
	routes.add_point(start_id, from)
	routes.add_point(target_id, target)
	for i in waypoint_count:
		var point := routes.get_point_position(i)
		if clear(from, point): routes.connect_points(start_id, i)
		if clear(target, point): routes.connect_points(target_id, i)
	var path := routes.get_point_path(start_id, target_id)
	routes.remove_point(start_id)
	routes.remove_point(target_id)
	return path[1] if path.size() > 1 else from

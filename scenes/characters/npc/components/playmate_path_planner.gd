class_name PlaymatePathPlanner
extends RefCounted

## Local, bounded A* detours backed by world physics; no navigation mesh required.
const CELL := 24.0
const BODY_OFFSET := Vector2(-1, -9)
const RADIUS := 10.0
const MAX_CELLS := 12000


## Clearance uses the NPC's ground-body footprint, not just a point in free space.
static func is_walkable(point: Vector2, space: PhysicsDirectSpaceState2D, exclude: Array[RID] = []) -> bool:
	if space == null: return true
	return space.intersect_shape(_query(point, exclude), 1).is_empty()


## Swept clearance prevents corner cutting and crossing thin fences between cells.
static func is_segment_clear(a: Vector2, b: Vector2, space: PhysicsDirectSpaceState2D, exclude: Array[RID] = []) -> bool:
	if space == null: return true
	var query := _query(a, exclude)
	query.motion = b - a
	var fractions := space.cast_motion(query)
	return fractions[0] >= 0.999 and is_walkable(b, space, exclude)


## Returns safe waypoints ending at the exact destination, or an empty route.
static func find_path(start: Vector2, goal: Vector2, space: PhysicsDirectSpaceState2D, exclude: Array[RID] = []) -> PackedVector2Array:
	if not is_walkable(goal, space, exclude): return PackedVector2Array()
	if is_segment_clear(start, goal, space, exclude): return PackedVector2Array([goal])
	var low := Vector2i((start.min(goal) / CELL).floor()) - Vector2i(8, 8)
	var high := Vector2i((start.max(goal) / CELL).ceil()) + Vector2i(8, 8)
	var region := Rect2i(low, high - low + Vector2i.ONE)
	if region.size.x * region.size.y > MAX_CELLS: return PackedVector2Array()
	var grid := AStarGrid2D.new()
	grid.region = region
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	# Half-diagonal padding makes narrow walls impassable even between samples.
	var query := _query(start, exclude)
	(query.shape as CircleShape2D).radius = 18.0
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var cell := Vector2i(x, y)
			query.transform.origin = Vector2(cell) * CELL + BODY_OFFSET
			grid.set_point_solid(cell, not space.intersect_shape(query, 1).is_empty())
	var first := _nearest_connected(start, grid, space, exclude)
	var last := _nearest_connected(goal, grid, space, exclude)
	if not grid.is_in_boundsv(first) or not grid.is_in_boundsv(last): return PackedVector2Array()
	var points := grid.get_point_path(first, last)
	if points.is_empty(): return points
	points.append(goal)
	# Greedy smoothing is allowed only across a collision-free body sweep.
	var path := PackedVector2Array()
	var previous := start
	var index := 0
	while index < points.size():
		var furthest := -1
		for next in range(points.size() - 1, index - 1, -1):
			if is_segment_clear(previous, points[next], space, exclude):
				furthest = next
				break
		if furthest < 0: return PackedVector2Array()
		path.append(points[furthest])
		previous = points[furthest]
		index = furthest + 1
	return path


## Connect off-grid endpoints using a safe sweep rather than opening blocked cells.
static func _nearest_connected(point: Vector2, grid: AStarGrid2D, space: PhysicsDirectSpaceState2D, exclude: Array[RID]) -> Vector2i:
	var center := Vector2i((point / CELL).round())
	var best := grid.region.position - Vector2i.ONE
	var distance := INF
	for x in range(center.x - 2, center.x + 3):
		for y in range(center.y - 2, center.y + 3):
			var cell := Vector2i(x, y)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell): continue
			var pos := Vector2(cell) * CELL
			if point.distance_squared_to(pos) < distance and is_segment_clear(point, pos, space, exclude):
				best = cell
				distance = point.distance_squared_to(pos)
	return best


static func _query(point: Vector2, exclude: Array[RID]) -> PhysicsShapeQueryParameters2D:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	query.shape = circle
	query.transform.origin = point + BODY_OFFSET
	query.collision_mask = 1
	query.exclude = exclude
	return query

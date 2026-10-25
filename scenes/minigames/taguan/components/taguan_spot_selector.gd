class_name TaguanSpotSelector
extends RefCounted

## Rejects blocked, unreachable, or crowded hiding destinations before assigning them.
const SPACING := 56.0


## A bounded candidate search avoids shared spots and destinations inside solid props.
static func choose(hider: Node2D, candidates: Array[Vector2], assigned: Dictionary, base: Vector2, tree: SceneTree) -> Variant:
	var space := hider.get_world_2d().direct_space_state if hider.is_inside_tree() else null
	var exclude: Array[RID] = []
	if hider is CollisionObject2D: exclude.append(hider.get_rid())
	var max_distance := INF
	var navigator: PlaymateSteeringNavigator = hider.get("navigator")
	if navigator != null:
		var coordinator := NodeUtils.find_taguan_coordinator(hider)
		var seconds: float = coordinator.counting_duration if coordinator != null else 15.0
		# Leave two seconds for acceleration and turns around cover.
		max_distance = navigator.stamina.sprint_distance_in(maxf(0, seconds - 2.0), navigator.walk_speed, navigator.sprint_speed)
	var positions := candidates.duplicate()
	var angle := randf() * TAU
	for index in range(24):
		positions.append(base + Vector2.from_angle(angle + index * TAU / 24.0) * (160.0 + (index % 3) * 40.0))
	for point: Vector2 in positions:
		if hider.global_position.distance_to(point) > max_distance: continue
		if point.distance_to(base) < StealthRules.MIN_HIDING_DISTANCE or not PlaymatePathPlanner.is_walkable(point, space, exclude): continue
		var occupied := false
		for other in assigned:
			if other != hider and point.distance_to(assigned[other]) < SPACING: occupied = true
		if tree != null:
			for other in tree.get_nodes_in_group("playmates"):
				if other != hider and point.distance_to(other.global_position) < 36.0: occupied = true
		if occupied: continue
		var path := PlaymatePathPlanner.find_path(hider.global_position, point, space, exclude)
		if path.is_empty(): continue
		var distance := 0.0
		var previous := hider.global_position
		for waypoint in path:
			distance += previous.distance_to(waypoint)
			previous = waypoint
		if distance <= max_distance: return point
	return null

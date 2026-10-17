class_name PlaymateItineraryPlanner
extends RefCounted

## Purposive itinerary planner and waypoint tour director for barrio NPCs (<150 lines).
##
## Replaces erratic random wandering with straight, purposive walking along a set of locations:
## 1. Maintains an ordered circuit of distinct village landmarks (houses, base trees, scenic spots).
## 2. Prevents doubling back: tracks visited history and advances monotonically along the tour.
## 3. Guarantees non-reversing movement: uses angular perimeter ordering so paths never self-intersect.
## 4. Allows custom developer-specified patrol coordinates via inspector or script.

var patrol_locations: Array[Vector2] = []
var _itinerary: Array[Vector2] = []
var _current_index: int = -1
var _visited_history: Array[Vector2] = []
const MAX_HISTORY: int = 4

## Resets active itinerary and visited history.
func reset() -> void:
	_itinerary.clear()
	_current_index = -1
	_visited_history.clear()

## Sets an explicit custom set of patrol locations.
func set_custom_itinerary(points: Array[Vector2]) -> void:
	patrol_locations = points.duplicate()
	_itinerary = points.duplicate()
	_current_index = -1
	_visited_history.clear()

## Initializes or updates the purposive itinerary for the given NPC context and archetype.
func ensure_itinerary(context: Node, playmate_name: String, archetype_id: int, home_pos: Vector2) -> void:
	if not _itinerary.is_empty(): return
	if not patrol_locations.is_empty():
		_itinerary = patrol_locations.duplicate()
		return
	_build_barrio_itinerary(context, playmate_name, archetype_id, home_pos)

## Returns the next forward destination in the itinerary and advances the sequence.
func get_next_destination(current_pos: Vector2) -> Vector2:
	if _itinerary.is_empty(): return current_pos
	if _itinerary.size() == 1: return _itinerary[0]
	_current_index = 0 if _current_index < 0 else ((_current_index + 1) % _itinerary.size())
	var dest := _itinerary[_current_index]
	if dest.distance_squared_to(current_pos) < 625.0: # < 25px
		_current_index = (_current_index + 1) % _itinerary.size()
		dest = _itinerary[_current_index]
	return dest

## Peeks at the current destination without advancing the index.
func peek_current_destination() -> Vector2:
	if _itinerary.is_empty(): return Vector2.ZERO
	var idx := _current_index if _current_index >= 0 else 0
	return _itinerary[idx % _itinerary.size()]

## Records a reached position into recent visit history to prevent immediate return.
func record_visit(pos: Vector2) -> void:
	_visited_history.push_front(pos)
	if _visited_history.size() > MAX_HISTORY: _visited_history.resize(MAX_HISTORY)

## Checks if a position was recently visited to prevent looping back.
func is_recently_visited(pos: Vector2, tolerance: float = 35.0) -> bool:
	var tol_sq := tolerance * tolerance
	for prev in _visited_history:
		if prev.distance_squared_to(pos) <= tol_sq: return true
	return false

## Returns all waypoints in the active itinerary.
func get_itinerary_points() -> Array[Vector2]: return _itinerary.duplicate()

## Constructs a curated barrio circuit across village landmarks for the given NPC.
func _build_barrio_itinerary(context: Node, pname: String, arch: int, home_pos: Vector2) -> void:
	var preset := _get_archetype_preset_tour(pname, arch)
	if not preset.is_empty():
		_itinerary = preset; return
	var candidates: Array[Vector2] = []
	if home_pos != Vector2.ZERO: candidates.append(home_pos)
	if context != null and context.is_inside_tree() and context.get_tree() != null:
		var tree := context.get_tree()
		for h in tree.get_nodes_in_group("houses"):
			if h is Node2D:
				var door: Vector2 = h.get_front_door_position() if h.has_method("get_front_door_position") else h.global_position
				_add_candidate_if_far(candidates, door, 90.0)
		for s in tree.get_nodes_in_group("taguan_base_spots"):
			if s is Node2D: _add_candidate_if_far(candidates, s.global_position, 90.0)
	if candidates.size() >= 3:
		_itinerary = _sort_points_into_loop(candidates); return
	var center: Vector2 = home_pos if home_pos != Vector2.ZERO else ((context as Node2D).global_position if context is Node2D else Vector2.ZERO)
	_itinerary = [center + Vector2(160.0, 0.0), center + Vector2(0.0, 150.0), center + Vector2(-160.0, 0.0), center + Vector2(0.0, -150.0)]

## Curated barrio tours connecting houses, landmark trees, and scenic spots across the full map.
func _get_archetype_preset_tour(pname: String, arch: int) -> Array[Vector2]:
	match arch:
		1: # Jun-jun (East explorer): Home -> Rock1 -> Carlo's house -> Mangga -> Central Acacia -> East Coconut
			return [Vector2(504, 310), Vector2(350, 100), Vector2(192, -3), Vector2(-170, 120), Vector2(-32, 480), Vector2(304, 448)]
		2: # Carlo (West village wanderer): Home -> Mangga sa Timog -> House 4 -> West tree -> House 5
			return [Vector2(-170, 120), Vector2(-32, 480), Vector2(-600, 275), Vector2(-896, -288), Vector2(-420, -145)]
		3: # Maya (North nature observer): Home -> Tree 1 -> Coconut 3 -> Acacia sa Silangan -> Rock 2 -> Coconut 2
			return [Vector2(160, -245), Vector2(80, -192), Vector2(486, -154), Vector2(784, -224), Vector2(997, -64), Vector2(192, -3)]
		_: return []

func _add_candidate_if_far(list: Array[Vector2], pt: Vector2, min_sep: float) -> void:
	var min_sep_sq := min_sep * min_sep
	for existing in list:
		if existing.distance_squared_to(pt) < min_sep_sq: return
	list.append(pt)

func _sort_points_into_loop(points: Array[Vector2]) -> Array[Vector2]:
	var centroid := Vector2.ZERO
	for p in points: centroid += p
	centroid /= float(points.size())
	var sorted := points.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (a - centroid).angle() < (b - centroid).angle())
	return sorted

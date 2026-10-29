class_name StealthRules
extends RefCounted

## One stealth policy for movement noise, sight, and active-match bush concealment.
const RANGE_FACTOR := 0.6
const MIN_HIDING_DISTANCE := 150.0


static func is_crouching(character: Node2D) -> bool:
	if not is_instance_valid(character): return false
	if "movement_ctrl" in character: return character.movement_ctrl.is_crouching
	return "is_crouching" in character and character.is_crouching


static func detection_distance(character: Node2D, normal: float) -> float:
	return normal * RANGE_FACTOR if is_crouching(character) else normal


## Only active hiders are constrained; normal exploration and seekers keep bushes.
static func can_hide(character: Node2D) -> bool:
	var coord := NodeUtils.find_taguan_coordinator(character)
	if coord == null or int(coord.phase) not in [2, 3] or coord.active_base == null: return true
	if not coord.hiders.has(character): return true
	return character.global_position.distance_to(coord.active_base.global_position) >= MIN_HIDING_DISTANCE


## A concealed hider is discovered by entering the same bush, not standing nearby.
static func shares_bush(seeker: Node2D, target: Node2D) -> bool:
	if not seeker.is_inside_tree(): return false
	for bush in seeker.get_tree().get_nodes_in_group("bushes"):
		if bush is Area2D and bush.overlaps_body(seeker) and bush.overlaps_body(target):
			return true
	return false


## Ground cover blocks close contact as well as distant vision for either seeker.
static func clear_contact(seeker: Node2D, target: Node2D) -> bool:
	if not is_instance_valid(seeker) or not is_instance_valid(target): return false
	if seeker.global_position.distance_to(target.global_position) > 40.0: return false
	if "is_hidden" in target and target.is_hidden and not shares_bush(seeker, target): return false
	if not seeker.is_inside_tree(): return true
	var query := PhysicsRayQueryParameters2D.create(seeker.global_position, target.global_position, 1)
	var excluded: Array[RID] = []
	for body in [seeker, target]:
		if body is CollisionObject2D: excluded.append(body.get_rid())
	query.exclude = excluded
	return seeker.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

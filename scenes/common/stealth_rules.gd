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

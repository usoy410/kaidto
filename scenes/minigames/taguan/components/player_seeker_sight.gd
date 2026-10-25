class_name PlayerSeekerSight
extends RefCounted

## Shared player-Taya visibility policy for rendering, spotting, and sound cues.
const NEAR_RADIUS := 45.0
const BEAM_DISTANCE := 240.0
const HALF_FOV := deg_to_rad(42.5)


## Cover blocks both near vision and the beam; bushes require shared occupancy.
static func can_see(player: Node2D, target: Node2D) -> bool:
	if not is_instance_valid(player) or not is_instance_valid(target):
		return false
	if "is_hidden" in target and target.is_hidden and not _shares_bush(player, target):
		return false
	var offset := target.global_position - player.global_position
	if offset.length() > NEAR_RADIUS:
		var powered := bool(player.get("flashlight_on")) if "flashlight_on" in player else false
		if "flashlight_equipped" in player:
			powered = powered and player.flashlight_equipped
		if not powered or offset.length() > StealthRules.detection_distance(target, BEAM_DISTANCE):
			return false
		var beam := player.get_node_or_null("flashlight") as PointLight2D
		var angle := beam.global_rotation if beam != null else Direction8.to_angle(player.facing_direction)
		if absf(wrapf(offset.angle() - angle, -PI, PI)) > HALF_FOV:
			return false
	if not player.is_inside_tree():
		return true
	var query := PhysicsRayQueryParameters2D.create(player.global_position, target.global_position, 1)
	var excluded: Array[RID] = []
	for body in [player, target]:
		if body is CollisionObject2D:
			excluded.append(body.get_rid())
	query.exclude = excluded
	return player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Physics overlaps, not distance alone, determine whether a bush was searched.
static func _shares_bush(player: Node2D, target: Node2D) -> bool:
	if not player.is_inside_tree():
		return false
	for bush in player.get_tree().get_nodes_in_group("bushes"):
		if bush is Area2D and bush.overlaps_body(player) and bush.overlaps_body(target):
			return true
	return false

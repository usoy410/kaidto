class_name SeekerTargetSight
extends RefCounted

## Visibility diagnostics shared by the cone scanner and its debug overlay.
static func inspect(cone: Node2D, target: Node2D) -> Dictionary:
	var result := {
		"is_visible": false,
		"reason": "invalid_target",
		"hit_point": Vector2.ZERO,
		"target_pos": Vector2.ZERO,
	}
	if target == null:
		return result

	var target_pos := target.global_position if (target.global_position != Vector2.ZERO or target.position == Vector2.ZERO) else target.position
	var source_pos := cone.global_position if (cone.global_position != Vector2.ZERO or cone.position == Vector2.ZERO) else cone.position
	result["target_pos"] = target_pos

	# 1. Bush Concealment check
	if "is_hidden" in target and target.is_hidden and not StealthRules.shares_bush(cone.get_parent(), target):
		result["reason"] = "stealth_hidden"
		return result

	# 2. Distance threshold
	var to_target := target_pos - source_pos
	var dist_sq := to_target.length_squared()
	var normal_range: float = cone.view_distance
	# Tanod uses its existing detection policy; only active Taguan seekers gain light awareness.
	var coord := NodeUtils.find_taguan_coordinator(cone)
	if coord != null and int(coord.phase) == 3 and coord.taya == cone.get_parent():
		normal_range *= BarrioLighting.range_factor(target)
	var distance := StealthRules.detection_distance(target, normal_range)
	if dist_sq > distance * distance or dist_sq <= 1.0:
		result["reason"] = "out_of_range"
		return result

	# 3. 85° FOV check
	var target_angle := to_target.angle()
	var angle_diff := absf(wrapf(target_angle - cone.facing_angle, -PI, PI))
	var half_fov := deg_to_rad(cone.fov_angle_deg * 0.5)
	if angle_diff > half_fov:
		result["reason"] = "out_of_fov"
		return result

	# 4. Raycast for wall/rock occlusion
	if not cone.is_inside_tree():
		result["is_visible"] = true
		result["reason"] = "visible"
		return result

	var space_state := cone.get_world_2d().direct_space_state
	if space_state == null:
		result["is_visible"] = true
		result["reason"] = "visible"
		return result

	var query := PhysicsRayQueryParameters2D.create(source_pos, target_pos, cone.collision_mask)
	var owner_node := cone.get_parent()
	var exclude_rids: Array[RID] = []
	if owner_node is CollisionObject2D:
		exclude_rids.append(owner_node.get_rid())
	if target is CollisionObject2D:
		exclude_rids.append(target.get_rid())
	query.exclude = exclude_rids

	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		result["is_visible"] = true
		result["reason"] = "visible"
	else:
		result["reason"] = "behind_wall"
		result["hit_point"] = hit.get("position", target_pos)

	return result

class_name PlaymateObstacleAvoider
extends RefCounted

## Surround awareness, whisker obstacle avoidance, and anti-stuck watchdog for NPCs.
##
## Inspired by commercial 2D RPGs (e.g., Chef RPG, Stardew Valley):
## 1. Projects sensory whiskers ahead and around the NPC to deflect away from obstacles before collision.
## 2. Slides along physical collision normals when contact occurs.
## 3. Monitors displacement with a stuck watchdog to nudge, reroute, or abandon blocked paths.
## 4. Validates prospective wander targets so NPCs never pick destinations inside solid obstacles.

## Emitted when the NPC is detected to be physically blocked for longer than stuck_time_threshold.
signal stuck_detected(position: Vector2, collision_normal: Vector2)

## Emitted when a stuck state has been resolved and progress resumes.
signal stuck_recovered()

## Emitted when a stuck NPC cannot find a way out after abandon_time_threshold.
signal stuck_abandoned()

## Distance in pixels for the forward sensing whisker.
var forward_whisker_length: float = 32.0

## Distance in pixels for the angled side whiskers (left / right).
var side_whisker_length: float = 24.0

## Distance in pixels for the wide lateral whiskers.
var wide_whisker_length: float = 18.0

## Whisker spread angles in radians (approx 35 degrees and 70 degrees).
var side_angle: float = deg_to_rad(35.0)
var wide_angle: float = deg_to_rad(70.0)

## Collision mask layer for environment geometry (Layer 1 by default).
var collision_mask: int = 1

## Stuck watchdog parameters
var stuck_time_threshold: float = 0.65
var abandon_time_threshold: float = 1.3
var min_progress_distance: float = 3.5

## Internal state
var _stuck_timer: float = 0.0
var _sample_timer: float = 0.0
var _sample_interval: float = 0.15
var _last_sample_position: Vector2 = Vector2.ZERO
var _is_stuck: bool = false
var _is_progress_stalled: bool = false
var _last_collision_normal: Vector2 = Vector2.ZERO
var _unstuck_nudge_direction: Vector2 = Vector2.ZERO


## Resets all watchdog timers and stuck tracking state.
func reset() -> void:
	_stuck_timer = 0.0
	_sample_timer = 0.0
	_last_sample_position = Vector2.ZERO
	_is_stuck = false
	_is_progress_stalled = false
	_last_collision_normal = Vector2.ZERO
	_unstuck_nudge_direction = Vector2.ZERO



## Records a physical slide collision from CharacterBody2D.move_and_slide().
func record_slide_collision(collision: KinematicCollision2D) -> void:
	if collision != null:
		_last_collision_normal = collision.get_normal()


## Computes surround-aware avoidance direction based on sensory whiskers and stuck status.
## Returns the adjusted move direction vector (normalized).
func compute_steering_direction(
	current_pos: Vector2,
	desired_dir: Vector2,
	space_state: PhysicsDirectSpaceState2D,
	exclude_rids: Array[RID] = []
) -> Vector2:
	if desired_dir.is_zero_approx():
		return Vector2.ZERO

	var base_dir := desired_dir.normalized()

	# If currently stuck, prioritize the unstuck nudge or slide normal
	if _is_stuck and not _unstuck_nudge_direction.is_zero_approx():
		return _unstuck_nudge_direction.normalized()

	# If space_state is not available (e.g. headless unit test without physics world), return base
	if space_state == null:
		if not _last_collision_normal.is_zero_approx():
			var slide := base_dir.slide(_last_collision_normal)
			if slide.length_squared() > 0.01:
				return slide.normalized()
		return base_dir

	# 1. Cast forward and side whiskers
	var fwd_hit := _cast_whisker(current_pos, base_dir, forward_whisker_length, space_state, exclude_rids)
	var left_hit := _cast_whisker(current_pos, base_dir.rotated(-side_angle), side_whisker_length, space_state, exclude_rids)
	var right_hit := _cast_whisker(current_pos, base_dir.rotated(side_angle), side_whisker_length, space_state, exclude_rids)

	# If no obstacles ahead, clear sailing!
	if not fwd_hit and not left_hit and not right_hit:
		# If we have residual collision normal from a recent slide, project along it
		if not _last_collision_normal.is_zero_approx() and base_dir.dot(_last_collision_normal) < -0.1:
			var slide := base_dir.slide(_last_collision_normal)
			if slide.length_squared() > 0.01:
				return slide.normalized()
		return base_dir

	# 2. Deflect around detected obstacles
	var deflected := base_dir

	if fwd_hit:
		# Forward is blocked! Choose whichever side is clearer
		if not right_hit and left_hit:
			# Left blocked, right open -> steer right
			deflected = base_dir.rotated(deg_to_rad(55.0))
		elif not left_hit and right_hit:
			# Right blocked, left open -> steer left
			deflected = base_dir.rotated(deg_to_rad(-55.0))
		elif not right_hit and not left_hit:
			# Both side whiskers open -> pick side closest to recent slide tangent or right
			if not _last_collision_normal.is_zero_approx():
				var slide := base_dir.slide(_last_collision_normal)
				deflected = slide if slide.length_squared() > 0.01 else base_dir.rotated(deg_to_rad(60.0))
			else:
				deflected = base_dir.rotated(deg_to_rad(55.0))
		else:
			# Both forward and immediate sides blocked! Check wide whiskers
			var wide_left := _cast_whisker(current_pos, base_dir.rotated(-wide_angle), wide_whisker_length, space_state, exclude_rids)
			var wide_right := _cast_whisker(current_pos, base_dir.rotated(wide_angle), wide_whisker_length, space_state, exclude_rids)
			if not wide_right:
				deflected = base_dir.rotated(deg_to_rad(85.0))
			elif not wide_left:
				deflected = base_dir.rotated(deg_to_rad(-85.0))
			elif not _last_collision_normal.is_zero_approx():
				deflected = _last_collision_normal.orthogonal()
	elif left_hit:
		# Obstacle brushing on the left -> nudge slightly right
		deflected = base_dir.rotated(deg_to_rad(25.0))
	elif right_hit:
		# Obstacle brushing on the right -> nudge slightly left
		deflected = base_dir.rotated(deg_to_rad(-25.0))

	# Blend with collision normal if sliding
	if not _last_collision_normal.is_zero_approx() and deflected.dot(_last_collision_normal) < 0.0:
		var slide := deflected.slide(_last_collision_normal)
		if slide.length_squared() > 0.01:
			deflected = slide

	return deflected.normalized()


## Updates stuck watchdog timer by evaluating displacement since last sample interval.
func update_stuck_watchdog(current_pos: Vector2, has_active_target: bool, delta: float) -> void:
	if not has_active_target:
		reset()
		return

	if _last_sample_position == Vector2.ZERO:
		_last_sample_position = current_pos

	_sample_timer += delta
	if _sample_timer >= _sample_interval:
		var progress := current_pos.distance_to(_last_sample_position)
		_last_sample_position = current_pos
		_sample_timer = 0.0
		_is_progress_stalled = (progress < min_progress_distance)

	if _is_progress_stalled:
		_stuck_timer += delta
		if _stuck_timer >= stuck_time_threshold and not _is_stuck:
			_is_stuck = true
			_pick_unstuck_nudge()
			stuck_detected.emit(current_pos, _last_collision_normal)
		elif _stuck_timer >= abandon_time_threshold:
			stuck_abandoned.emit()
			reset()
	else:
		if _is_stuck:
			_is_stuck = false
			stuck_recovered.emit()
		_stuck_timer = max(0.0, _stuck_timer - delta * 2.0)
		_last_collision_normal = Vector2.ZERO
		_unstuck_nudge_direction = Vector2.ZERO


## Whether the watchdog currently considers the NPC stuck.
func is_stuck() -> bool:
	return _is_stuck


## Returns the current stuck duration in seconds.
func get_stuck_time() -> float:
	return _stuck_timer


## Internal helper to pick an unstuck nudge direction orthogonal to collision normal.
func _pick_unstuck_nudge() -> void:
	if not _last_collision_normal.is_zero_approx():
		# Perpendicular to collision normal (sidestep along the wall)
		var perp := Vector2(-_last_collision_normal.y, _last_collision_normal.x)
		_unstuck_nudge_direction = perp if randf() < 0.5 else -perp
	else:
		# Random orthogonal nudge
		var angle := randf() * TAU
		_unstuck_nudge_direction = Vector2(cos(angle), sin(angle))


## Casts a ray whisker from start_pos in direction dir with length dist.
## Returns true if an obstacle on collision_mask was hit.
func _cast_whisker(
	start_pos: Vector2,
	dir: Vector2,
	dist: float,
	space_state: PhysicsDirectSpaceState2D,
	exclude_rids: Array[RID]
) -> bool:
	var query := PhysicsRayQueryParameters2D.create(
		start_pos,
		start_pos + dir.normalized() * dist,
		collision_mask,
		exclude_rids
	)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space_state.intersect_ray(query)
	return not hit.is_empty()


## Checks if a world position is clear of solid obstacles on collision_mask.
static func is_point_walkable(
	pos: Vector2,
	space_state: PhysicsDirectSpaceState2D,
	exclude_rids: Array[RID] = [],
	mask: int = 1
) -> bool:
	if space_state == null:
		return true
	var query := PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collision_mask = mask
	query.exclude = exclude_rids
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return space_state.intersect_point(query, 1).is_empty()


## Finds a clear wander target around origin that does not land inside static obstacles.
static func find_clear_wander_target(
	origin: Vector2,
	min_radius: float,
	max_radius: float,
	space_state: PhysicsDirectSpaceState2D,
	exclude_rids: Array[RID] = [],
	mask: int = 1
) -> Vector2:
	if space_state == null:
		var a := randf() * TAU
		return origin + Vector2(cos(a), sin(a)) * randf_range(min_radius, max_radius)

	# Try candidate angles to find an unobstructed target
	var initial_angle := randf() * TAU
	var candidate_count := 8
	for i in candidate_count:
		var angle := initial_angle + (float(i) * TAU / float(candidate_count))
		var dist := randf_range(min_radius, max_radius)
		var candidate := origin + Vector2(cos(angle), sin(angle)) * dist
		if is_point_walkable(candidate, space_state, exclude_rids, mask):
			return candidate

	# Fallback: smaller radius closer to origin
	var fallback_angle := randf() * TAU
	return origin + Vector2(cos(fallback_angle), sin(fallback_angle)) * min_radius

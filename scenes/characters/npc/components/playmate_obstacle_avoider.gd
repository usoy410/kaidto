class_name PlaymateObstacleAvoider
extends RefCounted

## Surround awareness, multi-whisker radar navigation, and anti-stuck watchdog for NPCs.
##
## Integrates WhiskerRadar for obstacle scanning and ContextSteerer for Interest/Danger mapping.
## Inspired by commercial 2D RPGs (e.g., Chef RPG, Stardew Valley):
## 1. Projects multi-whisker radar arrays spanning forward angles to avoid obstacles.
## 2. Slides smoothly along physical collision normals when contact occurs.
## 3. Monitors displacement with a stuck watchdog to nudge, reroute, or abandon blocked paths.
## 4. Validates prospective wander targets so NPCs never pick destinations inside solid obstacles.

const WhiskerRadar = preload("res://scenes/characters/npc/components/whisker_radar.gd")
const ContextSteerer = preload("res://scenes/characters/npc/components/context_steerer.gd")

## Emitted when the NPC is detected to be physically blocked for longer than stuck_time_threshold.
signal stuck_detected(position: Vector2, collision_normal: Vector2)

## Emitted when a stuck state has been resolved and progress resumes.
signal stuck_recovered()

## Emitted when a stuck NPC cannot find a way out after abandon_time_threshold.
signal stuck_abandoned()

## Radar sub-component projecting whisker beams.
var radar: WhiskerRadar = WhiskerRadar.new()

## Context steering engine resolving interest and danger vectors.
var steerer: ContextSteerer = ContextSteerer.new()

## Distance in pixels for the forward sensing whisker.
var forward_whisker_length: float:
	get: return radar.forward_whisker_length
	set(v): radar.forward_whisker_length = v

## Distance in pixels for the angled flank whiskers.
var side_whisker_length: float:
	get: return radar.side_whisker_length
	set(v): radar.side_whisker_length = v

## Distance in pixels for the wide lateral whiskers.
var wide_whisker_length: float:
	get: return radar.lateral_whisker_length
	set(v): radar.lateral_whisker_length = v

## Whisker spread angles in radians (55 degrees forward arc, 80 degrees lateral).
var side_angle: float:
	get: return radar.spread_angle
	set(v): radar.spread_angle = v
var wide_angle: float:
	get: return radar.lateral_angle
	set(v): radar.lateral_angle = v

## Collision mask layer for environment geometry (Layer 1 by default).
var collision_mask: int:
	get: return radar.collision_mask
	set(v): radar.collision_mask = v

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


## Resets all watchdog timers, stuck tracking state, and context steering smoothing.
func reset() -> void:
	_stuck_timer = 0.0
	_sample_timer = 0.0
	_last_sample_position = Vector2.ZERO
	_is_stuck = false
	_is_progress_stalled = false
	_last_collision_normal = Vector2.ZERO
	_unstuck_nudge_direction = Vector2.ZERO
	steerer.reset()


## Records a physical slide collision from CharacterBody2D.move_and_slide().
func record_slide_collision(collision: KinematicCollision2D) -> void:
	if collision != null:
		_last_collision_normal = collision.get_normal()


## Computes surround-aware avoidance direction based on multi-whisker radar and context steering.
## Returns the adjusted move direction vector (normalized).
func compute_steering_direction(
	current_pos: Vector2,
	desired_dir: Vector2,
	space_state: PhysicsDirectSpaceState2D,
	exclude_rids: Array[RID] = [],
	delta: float = 0.016,
	current_speed: float = 0.0
) -> Vector2:
	if desired_dir.is_zero_approx():
		return Vector2.ZERO

	var base_dir := desired_dir.normalized()

	# If currently stuck, prioritize the unstuck nudge vector
	if _is_stuck and not _unstuck_nudge_direction.is_zero_approx():
		return _unstuck_nudge_direction.normalized()

	# If physics world is unavailable, fall back to collision normal slide or base direction
	if space_state == null:
		if not _last_collision_normal.is_zero_approx() and base_dir.dot(_last_collision_normal) < 0.0:
			var slide := base_dir.slide(_last_collision_normal)
			if slide.length_squared() > 0.01:
				return slide.normalized()
		return base_dir

	# 1. Cast multi-whisker radar array (forward arc + lateral whiskers) with speed-scaled lookahead
	var radar_results := radar.cast_whiskers(current_pos, base_dir, space_state, exclude_rids, current_speed)

	# 2. Evaluate context steering (Interest vs Danger maps with temporal smoothing)
	return steerer.compute_context_direction(base_dir, radar_results, delta, _last_collision_normal)


## Returns debug whisker ray info for canvas visualization.
func get_debug_whiskers() -> Array[Dictionary]:
	return radar.get_debug_whiskers()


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
		var perp := Vector2(-_last_collision_normal.y, _last_collision_normal.x)
		_unstuck_nudge_direction = perp if randf() < 0.5 else -perp
	else:
		var angle := randf() * TAU
		_unstuck_nudge_direction = Vector2(cos(angle), sin(angle))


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

	var initial_angle := randf() * TAU
	var candidate_count := 8
	for i in candidate_count:
		var angle := initial_angle + (float(i) * TAU / float(candidate_count))
		var dist := randf_range(min_radius, max_radius)
		var candidate := origin + Vector2(cos(angle), sin(angle)) * dist
		if is_point_walkable(candidate, space_state, exclude_rids, mask):
			return candidate

	var fallback_angle := randf() * TAU
	return origin + Vector2(cos(fallback_angle), sin(fallback_angle)) * min_radius

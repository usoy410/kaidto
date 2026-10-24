class_name PlaymateSteeringNavigator
extends RefCounted

## Manages autonomous steering, velocity acceleration/friction, and arrival detection for Playmates.
##
## Offloads path steering, distance tolerances, and 8-way facing direction updates (<150 lines).

const FacingDirection = Direction8.FacingDirection
const PlaymateObstacleAvoider = preload("res://scenes/characters/npc/components/playmate_obstacle_avoider.gd")

## Emitted when the playmate arrives within tolerance of target_position.
signal reached_target(target: Vector2)

## Emitted when the facing direction changes.
signal facing_direction_changed(direction: FacingDirection)

## Emitted when the playmate is physically blocked or stuck against an obstacle.
signal stuck_detected(position: Vector2, normal: Vector2)

## Emitted when a blocked path is abandoned after exceeding the stuck threshold.
signal stuck_abandoned()

## Sub-component managing sensory whiskers, collision sliding, and stuck watchdog.
var obstacle_avoider: PlaymateObstacleAvoider = PlaymateObstacleAvoider.new()

## Standard walking speed in pixels per second.
var walk_speed: float = 120.0

## Sprint speed used when dashing for base or fleeing.
var sprint_speed: float = 200.0

## Kinematic acceleration rate in pixels per second squared.
var acceleration: float = 1200.0

## Kinematic friction deceleration rate in pixels per second squared.
var friction: float = 1400.0

## Distance tolerance in pixels to consider the target reached.
var arrival_tolerance: float = 10.0

## Current facing direction using shared Direction8 math.
var facing_direction: FacingDirection = FacingDirection.SOUTH:
	set(value):
		if facing_direction != value:
			facing_direction = value
			facing_direction_changed.emit(facing_direction)

## Target world position the playmate is navigating towards.
var target_position: Vector2 = Vector2.ZERO

## Whether active autonomous movement towards target_position is enabled.
var has_target: bool = false

## Each playmate owns a separate budget, including while idle or visually masked.
var stamina := StaminaController.new()
var _sprint_requested := false
## Effective sprint state drives animation and footsteps without losing intent.
var is_sprinting: bool:
	get: return _sprint_requested and not stamina.exhausted
	set(value): _sprint_requested = value
var _path := PackedVector2Array()
var _needs_path := true
var _repath_timer := 0.0

func _init() -> void:
	obstacle_avoider.stuck_detected.connect(_on_obstacle_stuck_detected)
	obstacle_avoider.stuck_abandoned.connect(_on_obstacle_stuck_abandoned)

func _on_obstacle_stuck_detected(pos: Vector2, norm: Vector2) -> void:
	_needs_path = true
	_repath_timer = 0.0
	stuck_detected.emit(pos, norm)

func _on_obstacle_stuck_abandoned() -> void:
	has_target = false
	stuck_abandoned.emit()

## Commands the playmate to move towards a target global position.
func move_to(target: Vector2, sprint: bool = false) -> void:
	is_sprinting = sprint
	if has_target and target_position.distance_to(target) < 1.0: return
	if not has_target or target_position.distance_to(target) > 96.0:
		_repath_timer = 0.0
		_path.clear()
		obstacle_avoider.reset()
	target_position = target
	has_target = true
	_needs_path = true

## Immediately halts autonomous movement and begins decelerating.
func stop_movement() -> void:
	has_target = false
	is_sprinting = false
	_path.clear()
	obstacle_avoider.reset()

## Computes updated velocity and facing direction toward target_position with surround awareness.
## Returns a dictionary: {"velocity": Vector2, "reached": bool}
func process_navigation(current_pos: Vector2, current_velocity: Vector2, delta: float, space_state: PhysicsDirectSpaceState2D = null, exclude_rids: Array[RID] = []) -> Dictionary:
	stamina.update(delta, _sprint_requested, has_target and current_velocity.length() > 1.0)
	var to_target := target_position - current_pos
	var distance := to_target.length()

	if distance <= arrival_tolerance:
		has_target = false
		obstacle_avoider.reset()
		reached_target.emit(target_position)
		return {"velocity": Vector2.ZERO, "reached": true}

	if not has_target: return {"velocity": Vector2.ZERO, "reached": false}
	if space_state != null:
		_repath_timer = maxf(0.0, _repath_timer - delta)
		# Following a moving player must not rebuild a physics grid every frame.
		if _needs_path and (_repath_timer <= 0.0 or _path.is_empty()):
			_path = PlaymatePathPlanner.find_path(current_pos, target_position, space_state, exclude_rids)
			_needs_path = false
			_repath_timer = 0.25
		if _path.is_empty():
			has_target = false
			stuck_abandoned.emit()
			return {"velocity": Vector2.ZERO, "reached": false}
		while _path.size() > 1 and current_pos.distance_to(_path[0]) < 6.0:
			_path.remove_at(0)
		to_target = _path[0] - current_pos
	# Watchdogs remain a fallback for unexpected changes in world geometry.
	obstacle_avoider.update_stuck_watchdog(current_pos, has_target, delta)
	if not has_target: return {"velocity": Vector2.ZERO, "reached": false}

	# Follow cleared waypoints; retain the old slide fallback without world physics.
	var raw_dir := to_target.normalized()
	var move_dir := raw_dir if space_state != null else obstacle_avoider.compute_steering_direction(current_pos, raw_dir, space_state, exclude_rids)

	facing_direction = Direction8.from_vector(move_dir)

	var speed := stamina.get_speed(walk_speed, sprint_speed, _sprint_requested)
	var desired_velocity := move_dir * speed
	var new_velocity := current_velocity.move_toward(desired_velocity, acceleration * delta)
	if stamina.exhausted: new_velocity = new_velocity.limit_length(stamina.exhausted_speed)

	return {"velocity": new_velocity, "reached": false}

## Applies deceleration when the character is stopping or idle.
func apply_friction(current_velocity: Vector2, delta: float) -> Vector2:
	stamina.update(delta, false, false)
	return current_velocity.move_toward(Vector2.ZERO, friction * delta)


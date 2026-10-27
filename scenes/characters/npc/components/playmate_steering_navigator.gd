class_name PlaymateSteeringNavigator
extends RefCounted

## Manages dynamic state steering (Wander, Follow, Flee), velocity smoothing, and arrival checks (<150 lines).
const FacingDirection = Direction8.FacingDirection
const PlaymateObstacleAvoider = preload("res://scenes/characters/npc/components/playmate_obstacle_avoider.gd")

## Dynamic steering states as illustrated in reference guides.
enum SteeringMode { WANDER, FOLLOW, FLEE }

signal reached_target(target: Vector2)
signal facing_direction_changed(direction: FacingDirection)
signal stuck_detected(position: Vector2, normal: Vector2)
signal stuck_abandoned()

var obstacle_avoider: PlaymateObstacleAvoider = PlaymateObstacleAvoider.new()
var steering_mode: SteeringMode = SteeringMode.WANDER
var walk_speed: float = 120.0; var sprint_speed: float = 200.0
var acceleration: float = 1200.0; var friction: float = 1400.0
var arrival_tolerance: float = 10.0; var follow_standoff_distance: float = 55.0

var facing_direction: FacingDirection = FacingDirection.SOUTH:
	set(value):
		if facing_direction != value:
			facing_direction = value; facing_direction_changed.emit(facing_direction)

## Target world position the playmate is navigating towards.
var target_position: Vector2 = Vector2.ZERO
## Active follow target node and threat detection references for steering modes.
var follow_target_node: Node2D = null
var threat_node: Node2D = null
var threat_position: Vector2 = Vector2.ZERO

## Whether active autonomous movement towards target_position is enabled.
var has_target: bool = false

## Each playmate owns a separate budget, including while idle or visually masked.
var stamina := StaminaController.new()
var _sprint_requested := false
var is_crouching := false
## Effective sprint state drives animation and footsteps without losing intent.
var is_sprinting: bool:
	get: return _sprint_requested and not stamina.exhausted and not is_crouching
	set(value): _sprint_requested = value
var _path := PackedVector2Array()
var _needs_path := true
var _repath_timer := 0.0

func _init() -> void:
	obstacle_avoider.stuck_detected.connect(_on_obstacle_stuck_detected)
	obstacle_avoider.stuck_abandoned.connect(_on_obstacle_stuck_abandoned)

func _on_obstacle_stuck_detected(position: Vector2, normal: Vector2) -> void:
	_needs_path = true
	_repath_timer = 0.0
	stuck_detected.emit(position, normal)

func _on_obstacle_stuck_abandoned() -> void:
	has_target = false
	_path.clear()
	stuck_abandoned.emit()

## Commands the playmate to move towards a target global position (Curiosity Wander mode).
func move_to(target: Vector2, sprint: bool = false) -> void:
	steering_mode = SteeringMode.WANDER
	follow_target_node = null
	threat_node = null
	is_sprinting = sprint
	if has_target and target_position.distance_to(target) < 1.0: return
	if not has_target or target_position.distance_to(target) > 96.0:
		_repath_timer = 0.0
		_path.clear()
		obstacle_avoider.reset()
	target_position = target
	has_target = true
	_needs_path = true

## Commands the playmate to follow a target Node2D, maintaining a standoff distance.
func follow_target(node: Node2D, standoff: float = 55.0, sprint: bool = false) -> void:
	steering_mode = SteeringMode.FOLLOW; follow_target_node = node; follow_standoff_distance = standoff
	threat_node = null; has_target = true; is_sprinting = sprint
	obstacle_avoider.reset()

## Commands the playmate to flee from a threat node or threat coordinate.
func flee_from(threat: Variant, sprint: bool = true) -> void:
	steering_mode = SteeringMode.FLEE
	if threat is Node2D: threat_node = threat; threat_position = threat.global_position
	elif threat is Vector2: threat_node = null; threat_position = threat
	follow_target_node = null; has_target = true; is_sprinting = sprint
	obstacle_avoider.reset()

## Immediately halts autonomous movement and begins decelerating.
func stop_movement() -> void:
	has_target = false; is_sprinting = false; follow_target_node = null; threat_node = null
	_path.clear()
	obstacle_avoider.reset()

## Computes updated velocity and facing direction with multi-whisker radar awareness.
## Returns a dictionary: {"velocity": Vector2, "reached": bool}
func process_navigation(
	current_pos: Vector2,
	current_velocity: Vector2,
	delta: float,
	space_state: PhysicsDirectSpaceState2D = null,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	stamina.update(delta, _sprint_requested and not is_crouching, has_target and current_velocity.length() > 1.0)
	var raw_dir := Vector2.ZERO
	var should_stop := false

	match steering_mode:
		SteeringMode.FOLLOW:
			var target_pos := follow_target_node.global_position if is_instance_valid(follow_target_node) else target_position
			var to_target := target_pos - current_pos
			var dist := to_target.length()
			if dist <= follow_standoff_distance:
				should_stop = true
				if dist > 2.0:
					facing_direction = Direction8.from_vector(to_target)
			else:
				raw_dir = to_target.normalized()

		SteeringMode.FLEE:
			var t_pos := threat_node.global_position if is_instance_valid(threat_node) else threat_position
			var away := current_pos - t_pos
			raw_dir = away.normalized() if away.length_squared() > 1.0 else Vector2.UP

		SteeringMode.WANDER:
			var to_target := target_position - current_pos
			if to_target.length() <= arrival_tolerance:
				has_target = false
				obstacle_avoider.reset()
				reached_target.emit(target_position)
				return {"velocity": Vector2.ZERO, "reached": true}
			raw_dir = to_target.normalized()
			if space_state != null:
				_repath_timer = maxf(0.0, _repath_timer - delta)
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
				raw_dir = (_path[0] - current_pos).normalized()

	if should_stop or raw_dir.is_zero_approx():
		var decel := current_velocity.move_toward(Vector2.ZERO, friction * delta)
		return {"velocity": decel, "reached": should_stop}

	obstacle_avoider.update_stuck_watchdog(current_pos, has_target, delta)
	var cur_speed := current_velocity.length()
	var move_dir := raw_dir if space_state != null and steering_mode == SteeringMode.WANDER else obstacle_avoider.compute_steering_direction(current_pos, raw_dir, space_state, exclude_rids, delta, cur_speed)
	# Anticipatory facing: look ahead into the steering turn direction
	if not move_dir.is_zero_approx() and (cur_speed > 8.0 or raw_dir.length_squared() > 0.05):
		facing_direction = Direction8.from_vector(move_dir)

	var target_speed := stamina.get_speed(walk_speed, sprint_speed, _sprint_requested and not is_crouching)
	if is_crouching: target_speed *= 0.5
	# Smooth standoff deceleration curve when nearing follow distance
	if steering_mode == SteeringMode.FOLLOW:
		var target_pos := follow_target_node.global_position if is_instance_valid(follow_target_node) else target_position
		var dist := current_pos.distance_to(target_pos)
		var slow_radius := follow_standoff_distance + 35.0
		if dist < slow_radius:
			var factor := clampf((dist - follow_standoff_distance) / 35.0, 0.15, 1.0)
			target_speed *= (factor * factor)

	var desired_velocity := move_dir * target_speed
	var new_velocity := current_velocity.move_toward(desired_velocity, acceleration * delta)
	if is_crouching: new_velocity = new_velocity.limit_length(target_speed)
	if stamina.exhausted:
		new_velocity = new_velocity.limit_length(stamina.exhausted_speed)
	return {"velocity": new_velocity, "reached": false}


## Applies deceleration when the character is stopping or idle.
func apply_friction(current_velocity: Vector2, delta: float) -> Vector2:
	stamina.update(delta, false, false)
	return current_velocity.move_toward(Vector2.ZERO, friction * delta)

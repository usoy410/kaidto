class_name PlayerMovementController
extends RefCounted

## Manages 8-way directional kinematic movement, acceleration, and facing buffers.
##
## Offloads input gathering, isometric projection conversion, velocity smoothing,
## and diagonal facing direction hold buffers from the Player CharacterBody2D (<150 lines).

const FacingDirection = Direction8.FacingDirection

## Emitted when running mode is toggled on or off.
signal running_mode_toggled(is_running: bool)

## Emitted when the 8-way facing direction changes.
signal facing_direction_changed(direction: FacingDirection)

## Normal walking speed in pixels per second.
var speed: float = 120.0

## Running speed in pixels per second when running mode is active.
var sprint_speed: float = 200.0

## Acceleration rate when speeding up or switching directions.
var acceleration: float = 900.0

## Deceleration rate when releasing movement keys or stick.
var friction: float = 1200.0

## Shared energy budget; keep requested sprint separate from exhaustion lockout.
var stamina := StaminaController.new()
var _run_requested := false
## Crouch overrides sprint intent and notifies the existing run-button binding.
var is_crouching: bool = false:
	set(value):
		var was_running := is_running
		is_crouching = value
		if was_running != is_running: running_mode_toggled.emit(is_running)
## Effective running state used by animation, sound, and the run button.
var is_running: bool:
	get: return _run_requested and not stamina.exhausted and not is_crouching
	set(value):
		var was_running := is_running
		_run_requested = value
		if was_running != is_running: running_mode_toggled.emit(is_running)

## Direct analog movement vector supplied by mobile virtual joystick or touch controls.
var touch_movement_vector: Vector2 = Vector2.ZERO

## When enabled, snaps analog stick movement vector to nearest of 8 discrete directions.
var snap_to_8_directions: bool = false

## When enabled, rotates input axes by 45 degrees to align with 2:1 isometric tiles.
var isometric_controls: bool = false

## Buffer duration in seconds to preserve diagonal facing when releasing movement keys.
var diagonal_buffer_time: float = 0.12

## Current 8-way facing direction, defaults to SOUTH_EAST to match isometric resting stance.
var facing_direction: FacingDirection = FacingDirection.SOUTH_EAST:
	set(value):
		if facing_direction != value:
			facing_direction = value
			facing_direction_changed.emit(facing_direction)

var _last_diagonal_direction: FacingDirection = FacingDirection.SOUTH_EAST
var _time_since_diagonal_input: float = 999.0
var _pending_cardinal_direction: FacingDirection = FacingDirection.SOUTH
var _cardinal_hold_timer: float = 0.0


## Gathers normalized directional input from input actions with fallback to UI actions.
func get_movement_input() -> Vector2:
	var raw_input := touch_movement_vector
	if raw_input == Vector2.ZERO:
		raw_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if raw_input == Vector2.ZERO:
		raw_input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if snap_to_8_directions and raw_input != Vector2.ZERO:
		var snapped_angle: float = round(raw_input.angle() / (PI / 4.0)) * (PI / 4.0)
		raw_input = Vector2.from_angle(snapped_angle) * raw_input.length()

	if isometric_controls and raw_input != Vector2.ZERO:
		var iso_x := raw_input.x - raw_input.y
		var iso_y := (raw_input.x + raw_input.y) * 0.5
		return Vector2(iso_x, iso_y).normalized()

	return raw_input


## Smoothly accelerates or decelerates current velocity toward the target velocity.
func calculate_velocity(current_velocity: Vector2, input_vector: Vector2, delta: float) -> Vector2:
	var was_running := is_running
	stamina.update(delta, _run_requested and not is_crouching, input_vector != Vector2.ZERO and current_velocity.length() > 1.0)
	if was_running != is_running: running_mode_toggled.emit(is_running)
	if stamina.exhausted: current_velocity = current_velocity.limit_length(stamina.exhausted_speed)
	var target_speed := stamina.get_speed(speed, sprint_speed, _run_requested)
	if is_crouching: target_speed = stamina.get_speed(speed, sprint_speed, false) * 0.5
	if is_crouching: current_velocity = current_velocity.limit_length(target_speed)
	var target_velocity := input_vector * target_speed

	if input_vector != Vector2.ZERO:
		return current_velocity.move_toward(target_velocity, acceleration * delta)
	return current_velocity.move_toward(Vector2.ZERO, friction * delta)


## Resolves input vector into an 8-way facing direction with diagonal buffer grace period.
func update_facing_direction(input_vector: Vector2, delta: float, was_moving: bool) -> void:
	if input_vector == Vector2.ZERO:
		return

	var target_dir := Direction8.from_vector(input_vector)

	if Direction8.is_diagonal(target_dir):
		facing_direction = target_dir
		_last_diagonal_direction = target_dir
		_time_since_diagonal_input = 0.0
		_cardinal_hold_timer = 0.0
	else:
		_time_since_diagonal_input += delta
		if Direction8.is_diagonal(facing_direction) and was_moving:
			if _pending_cardinal_direction != target_dir:
				_pending_cardinal_direction = target_dir
				_cardinal_hold_timer = 0.0
			_cardinal_hold_timer += delta
			if _cardinal_hold_timer >= diagonal_buffer_time:
				facing_direction = target_dir
		else:
			facing_direction = target_dir
			_cardinal_hold_timer = 0.0


## Maintains the last diagonal facing briefly when stopping to avoid abrupt snap to cardinal.
func on_movement_stopped(delta: float) -> void:
	_time_since_diagonal_input += delta
	if _time_since_diagonal_input <= (diagonal_buffer_time + 0.05):
		facing_direction = _last_diagonal_direction
	_cardinal_hold_timer = 0.0


## Toggles running / sprinting state.
func toggle_running() -> void:
	is_running = not _run_requested

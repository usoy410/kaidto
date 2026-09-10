class_name Player
extends CharacterBody2D

## Player controller for top-down / isometric 2D gameplay.
## Handles 8-way directional movement, smooth acceleration/deceleration,
## directional sprite animations (east, north, south, west), and input mapping.

enum FacingDirection {
	EAST,
	NORTH,
	SOUTH,
	WEST
}

@export_group("Movement Settings")
## Normal walking speed in pixels per second.
@export var speed: float = 220.0

## Acceleration rate when speeding up or switching directions.
## Higher values give more responsive, instantaneous control.
@export var acceleration: float = 1400.0

## Deceleration rate when releasing movement keys.
## Prevents abrupt jarring stops while remaining responsive.
@export var friction: float = 1200.0

## Optional sprint speed when holding the sprint key (Shift).
@export var sprint_speed: float = 340.0

## When enabled, rotates input axes by 45 degrees to align with isometric tiles.
## When false (default), movement is standard intuitive screen-space (W=up, S=down, etc.).
@export var isometric_controls: bool = false

@export_group("References")
## Node reference to the player's AnimatedSprite2D.
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

## Tracks the current cardinal facing direction so idle animations persist correctly.
var facing_direction: FacingDirection = FacingDirection.SOUTH


func _ready() -> void:
	# Ensure fallback actions exist in InputMap in case project settings are modified
	_ensure_input_fallbacks()
	# Start with default idle animation
	_update_animation(false)


func _physics_process(delta: float) -> void:
	var input_vector: Vector2 = _get_movement_input()
	var is_moving: bool = input_vector != Vector2.ZERO

	if is_moving:
		_update_facing_direction(input_vector)

	_apply_movement(input_vector, delta)
	_update_animation(is_moving)
	move_and_slide()


## Gathers normalized directional input from input actions with fallback to WASD/arrows.
func _get_movement_input() -> Vector2:
	var raw_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Fallback to default ui_* actions if custom move_* actions are unassigned
	if raw_input == Vector2.ZERO:
		raw_input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if isometric_controls and raw_input != Vector2.ZERO:
		# Convert 2D screen input to 2:1 isometric ground projection:
		# X isometric = input.x - input.y
		# Y isometric = (input.x + input.y) * 0.5
		var iso_x := raw_input.x - raw_input.y
		var iso_y := (raw_input.x + raw_input.y) * 0.5
		return Vector2(iso_x, iso_y).normalized()

	return raw_input


## Smoothly accelerates or decelerates velocity toward the target velocity.
func _apply_movement(input_vector: Vector2, delta: float) -> void:
	var target_speed := speed
	if Input.is_key_pressed(KEY_SHIFT):
		target_speed = sprint_speed

	var target_velocity := input_vector * target_speed

	if input_vector != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


## Resolves 8-way input vector into the primary 4-way cardinal facing direction.
## We compare absolute X and Y to favor the dominant movement axis.
func _update_facing_direction(input_vector: Vector2) -> void:
	if abs(input_vector.x) > abs(input_vector.y):
		facing_direction = FacingDirection.EAST if input_vector.x > 0.0 else FacingDirection.WEST
	else:
		facing_direction = FacingDirection.SOUTH if input_vector.y > 0.0 else FacingDirection.NORTH


## Plays the corresponding walk or idle animation based on movement state and facing direction.
func _update_animation(is_moving: bool) -> void:
	if animated_sprite == null:
		return

	var direction_prefix := _get_direction_prefix(facing_direction)
	var animation_suffix := "_walk" if is_moving else "_idle"
	var target_animation := direction_prefix + animation_suffix

	if animated_sprite.animation != target_animation:
		animated_sprite.play(target_animation)


## Helper returning the string prefix matching the current FacingDirection.
func _get_direction_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.EAST:
			return "east"
		FacingDirection.NORTH:
			return "north"
		FacingDirection.WEST:
			return "west"
		FacingDirection.SOUTH:
			return "south"
		_:
			return "south"


## Failsafe method ensuring standard WASD and Arrow key mappings exist in InputMap.
func _ensure_input_fallbacks() -> void:
	var mappings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
	}

	for action in mappings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for key_code in mappings[action]:
				var event := InputEventKey.new()
				event.physical_keycode = key_code
				InputMap.action_add_event(action, event)

class_name Player
extends CharacterBody2D

## Kinematic player controller for top-down 2D barrio simulation in Project Kaidto.
##
## Coordinates 8-way directional movement, physics acceleration/friction, animation playback,
## and user input dispatch. Lighting and day/night adaptation are delegated to modular sub-components.

const FacingDirection = Direction8.FacingDirection

## Emitted when the flashlight equipped state changes.
signal flashlight_equipped_changed(is_equipped: bool)

## Emitted when the flashlight beam is toggled on or off.
signal flashlight_toggled(is_on: bool)

## Emitted when running mode is toggled on or off via Shift or sprint action.
signal running_mode_toggled(is_running: bool)

## Emitted when the player activates the interaction action or button.
signal interacted()

@export_group("Lighting References")
## Directional flashlight PointLight2D cone node.
@onready var flashlight: PointLight2D = $flashlight

## Ambient circular PointLight2D node providing base visibility on the ground around the player.
@onready var circle_light: PointLight2D = $PointLight2D

## Dedicated subtle PointLight2D that illuminates the player figure in pitch dark environments.
@onready var player_glow: PointLight2D = $PlayerGlow

## Sub-controllers managing specialized player sub-systems
var flashlight_ctrl: FlashlightController = FlashlightController.new()
var light_adapter: DayNightLightAdapter = DayNightLightAdapter.new()

@export_group("Day & Night Integration")
## Reference to the active DayNightCycle in the scene. Auto-detected via NodeUtils if null.
@export var day_night_cycle: DayNightCycle:
	get: return light_adapter.day_night_cycle
	set(value): light_adapter.bind_cycle(value)

## If true, automatically hides circle light during morning/daytime and shows it at night.
@export var auto_circle_light: bool:
	get: return light_adapter.auto_circle_light
	set(value): light_adapter.auto_circle_light = value

## Base energy intensity for the ground circle light when illuminated at night.
@export var circle_light_energy: float:
	get: return light_adapter.circle_light_energy
	set(value): light_adapter.circle_light_energy = value

@export_group("Lighting Settings")
## Whether the ambient circle light around the player is active.
@export var circle_light_enabled: bool:
	get: return light_adapter.circle_light_enabled
	set(value): light_adapter.circle_light_enabled = value

## Color tint for the ground circle light around the player's feet.
@export var circle_light_color: Color:
	get: return light_adapter.circle_light_color
	set(value): light_adapter.circle_light_color = value

## Whether the player currently has the flashlight equipped in their hands.
@export var flashlight_equipped: bool:
	get: return flashlight_ctrl.is_equipped
	set(value): flashlight_ctrl.is_equipped = value

## Whether the flashlight beam is turned on. Toggleable with the F key.
@export var flashlight_on: bool:
	get: return flashlight_ctrl.is_on
	set(value): flashlight_ctrl.is_on = value

## Color tint of the flashlight beam.
@export var flashlight_color: Color:
	get: return flashlight_ctrl.color
	set(value): flashlight_ctrl.color = value

## Whether the flashlight casts dynamic 2D shadows behind solid obstacles.
@export var flashlight_shadow_enabled: bool:
	get: return flashlight_ctrl.shadow_enabled
	set(value): flashlight_ctrl.shadow_enabled = value

## Soft shadow blur amount for the flashlight (PCF5 filter).
@export var flashlight_shadow_smooth: float:
	get: return flashlight_ctrl.shadow_smooth
	set(value): flashlight_ctrl.shadow_smooth = value

## Whether the subtle figure glow on the player is active.
@export var player_glow_enabled: bool:
	get: return light_adapter.player_glow_enabled
	set(value): light_adapter.player_glow_enabled = value

## Energy intensity of the player figure glow.
@export var player_glow_energy: float:
	get: return light_adapter.player_glow_energy
	set(value): light_adapter.player_glow_energy = value

## Color tint of the player figure glow.
@export var player_glow_color: Color:
	get: return light_adapter.player_glow_color
	set(value): light_adapter.player_glow_color = value

@export var smooth_flashlight_rotation: bool:
	get: return flashlight_ctrl.smooth_rotation
	set(value): flashlight_ctrl.smooth_rotation = value

@export var flashlight_rotation_speed: float:
	get: return flashlight_ctrl.rotation_speed
	set(value): flashlight_ctrl.rotation_speed = value

@export var flashlight_pivot: Vector2:
	get: return flashlight_ctrl.pivot
	set(value): flashlight_ctrl.pivot = value

@export var flashlight_hand_distance: float:
	get: return flashlight_ctrl.hand_distance
	set(value): flashlight_ctrl.hand_distance = value

@export var flashlight_beam_offset: Vector2:
	get: return flashlight_ctrl.beam_offset
	set(value): flashlight_ctrl.beam_offset = value

@export_group("Movement Settings")
## Normal walking speed in pixels per second.
@export var speed: float = 120.0

## Acceleration rate when speeding up or switching directions.
@export var acceleration: float = 900.0

## Deceleration rate when releasing movement keys.
@export var friction: float = 1200.0

## Running speed in pixels per second when running mode is toggled on.
@export var sprint_speed: float = 200.0

## Whether running mode is currently toggled on. Toggleable via Shift key or sprint action.
@export var is_running: bool = false:
	set(value):
		if is_running != value:
			is_running = value
			running_mode_toggled.emit(is_running)

## Direct analog movement vector supplied by mobile virtual joystick or touch controls.
var touch_movement_vector: Vector2 = Vector2.ZERO

## When enabled, snaps analog stick movement vector to the nearest of 8 discrete directions.
@export var snap_to_8_directions: bool = false

## When enabled, rotates input axes by 45 degrees to align with 2:1 isometric tiles.
@export var isometric_controls: bool = false

## Buffer duration in seconds to preserve diagonal facing when releasing movement keys or stick.
@export var diagonal_buffer_time: float = 0.12

@export_group("References")
## Node reference to the player's AnimatedSprite2D.
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

## Current 8-way facing direction, defaults to SOUTH_EAST to match isometric resting stance.
var facing_direction: FacingDirection = FacingDirection.SOUTH_EAST

var _last_diagonal_direction: FacingDirection = FacingDirection.SOUTH_EAST
var _time_since_diagonal_input: float = 999.0
var _pending_cardinal_direction: FacingDirection = FacingDirection.SOUTH
var _cardinal_hold_timer: float = 0.0
var _was_moving: bool = false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1

	# Wire sub-controller signals to public Player signals
	flashlight_ctrl.equipped_changed.connect(func(eq: bool) -> void: flashlight_equipped_changed.emit(eq))
	flashlight_ctrl.toggled.connect(func(on: bool) -> void: flashlight_toggled.emit(on))
	flashlight_ctrl.setup(flashlight, facing_direction)

	var cycle := light_adapter.day_night_cycle
	if cycle == null:
		cycle = NodeUtils.find_day_night_cycle(self)
	light_adapter.setup(circle_light, player_glow, cycle, self)

	_update_animation(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_flashlight"):
		toggle_flashlight()
		var vp := get_viewport()
		if vp != null: vp.set_input_as_handled()
		return

	if event.is_action_pressed("sprint"):
		toggle_running_mode()
		var vp := get_viewport()
		if vp != null: vp.set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		interact()
		var vp := get_viewport()
		if vp != null: vp.set_input_as_handled()
		return


func _physics_process(delta: float) -> void:
	var input_vector: Vector2 = _get_movement_input()
	var is_moving: bool = input_vector != Vector2.ZERO

	if is_moving:
		_update_facing_direction(input_vector, delta)
	else:
		_on_movement_stopped(delta)

	_was_moving = is_moving
	_apply_movement(input_vector, delta)
	_update_animation(is_moving)
	flashlight_ctrl.update_transform(delta, facing_direction)
	move_and_slide()


## Gathers normalized directional input from input actions with fallback to UI actions.
func _get_movement_input() -> Vector2:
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


func toggle_running_mode() -> void: set_running_mode(not is_running)
func set_running_mode(enabled: bool) -> void: is_running = enabled
func is_running_mode_active() -> bool: return is_running
func _is_sprinting() -> bool: return is_running
func interact() -> void: interacted.emit()

func toggle_flashlight() -> void: flashlight_ctrl.toggle()
func set_flashlight_on(turn_on: bool) -> void: flashlight_ctrl.is_on = turn_on
func equip_flashlight(equipped: bool = true) -> void: flashlight_ctrl.is_equipped = equipped
func unequip_flashlight() -> void: equip_flashlight(false)
func is_flashlight_equipped() -> bool: return flashlight_ctrl.is_equipped
func is_flashlight_on() -> bool: return flashlight_ctrl.is_equipped and flashlight_ctrl.is_on

func toggle_circle_light() -> void: set_circle_light_on(not circle_light_enabled)
func set_circle_light_on(turn_on: bool) -> void: _set_circle_light_visible(turn_on, false)
func is_circle_light_on() -> bool: return circle_light_enabled
func _set_circle_light_visible(vis: bool, immediate: bool = false) -> void: light_adapter.set_circle_light_visible(vis, immediate)

func toggle_player_glow() -> void: set_player_glow_on(not player_glow_enabled)
func set_player_glow_on(turn_on: bool) -> void: player_glow_enabled = turn_on
func is_player_glow_on() -> bool: return player_glow_enabled

func _get_direction_angle(direction: FacingDirection) -> float: return Direction8.to_angle(direction)
func _update_flashlight_transform(delta: float, snap_immediate: bool = false) -> void: flashlight_ctrl.update_transform(delta, facing_direction, snap_immediate)
func _update_flashlight_visibility() -> void: flashlight_ctrl._update_visibility()


## Smoothly accelerates or decelerates velocity toward the target velocity.
func _apply_movement(input_vector: Vector2, delta: float) -> void:
	var target_speed := sprint_speed if is_running else speed
	var target_velocity := input_vector * target_speed

	if input_vector != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


## Resolves input vector into an 8-way facing direction with diagonal buffer grace period.
func _update_facing_direction(input_vector: Vector2, delta: float) -> void:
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
		if Direction8.is_diagonal(facing_direction) and _was_moving:
			if _pending_cardinal_direction != target_dir:
				_pending_cardinal_direction = target_dir
				_cardinal_hold_timer = 0.0
			_cardinal_hold_timer += delta
			if _cardinal_hold_timer >= diagonal_buffer_time:
				facing_direction = target_dir
		else:
			facing_direction = target_dir
			_cardinal_hold_timer = 0.0


func _on_movement_stopped(delta: float) -> void:
	_time_since_diagonal_input += delta
	if _time_since_diagonal_input <= (diagonal_buffer_time + 0.05):
		facing_direction = _last_diagonal_direction
	_cardinal_hold_timer = 0.0


func _update_animation(is_moving: bool) -> void:
	if animated_sprite == null:
		return

	var target_animation := _resolve_animation_name(facing_direction, is_moving)
	if target_animation != "" and animated_sprite.animation != target_animation:
		animated_sprite.play(target_animation)

	if is_moving and is_running and speed > 0.0:
		animated_sprite.speed_scale = sprint_speed / speed
	else:
		animated_sprite.speed_scale = 1.0


## Resolves available animation name in SpriteFrames using Direction8 conventions and fallbacks.
func _resolve_animation_name(direction: FacingDirection, is_moving: bool) -> String:
	var frames: SpriteFrames = animated_sprite.sprite_frames
	if frames == null:
		return ""

	var primary_prefix := Direction8.get_direction_prefix(direction)
	var alt_prefix := Direction8.get_alternate_prefix(direction)
	var suffix := "_walk" if is_moving else "_idle"

	if _has_valid_animation(frames, primary_prefix + suffix):
		return primary_prefix + suffix

	if alt_prefix != "" and _has_valid_animation(frames, alt_prefix + suffix):
		return alt_prefix + suffix

	if is_moving:
		var cardinal_prefix := Direction8.get_cardinal_fallback_prefix(direction)
		if _has_valid_animation(frames, cardinal_prefix + "_walk"):
			return cardinal_prefix + "_walk"
		if _has_valid_animation(frames, primary_prefix + "_idle"):
			return primary_prefix + "_idle"
		if alt_prefix != "" and _has_valid_animation(frames, alt_prefix + "_idle"):
			return alt_prefix + "_idle"
	else:
		var cardinal_prefix := Direction8.get_cardinal_fallback_prefix(direction)
		if _has_valid_animation(frames, cardinal_prefix + "_idle"):
			return cardinal_prefix + "_idle"

	return ""


func _has_valid_animation(frames: SpriteFrames, anim_name: String) -> bool:
	return frames.has_animation(anim_name) and frames.get_frame_count(anim_name) > 0

class_name Player
extends CharacterBody2D

## Kinematic player controller for top-down 2D barrio simulation in Project Kaidto.
##
## Acts as a high-level orchestrator coordinating modular sub-controllers:
## - PlayerMovementController: Kinematics, acceleration, and 8-way facing buffers.
## - PlayerAnimator: Directional sprite animation selection and playback.
## - PlayerInteractionHandler: Input event dispatching, interactions, and skills.
## - FlashlightController: Aiming, rotation, and dynamic 2D shadows.
## - DayNightLightAdapter: Ambient ground circle light and night adaptation.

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
@onready var flashlight: PointLight2D = $flashlight
@onready var circle_light: PointLight2D = $PointLight2D
@onready var player_glow: PointLight2D = $PlayerGlow

@export_group("References")
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

const PlayerMovementController = preload("res://scenes/characters/player/components/player_movement_controller.gd")
const PlayerAnimator = preload("res://scenes/characters/player/components/player_animator.gd")
const PlayerInteractionHandler = preload("res://scenes/characters/player/components/player_interaction_handler.gd")
const FlashlightController = preload("res://scenes/characters/player/components/flashlight_controller.gd")
const DayNightLightAdapter = preload("res://scenes/characters/player/components/day_night_light_adapter.gd")
const FootstepSpawner = preload("res://scenes/effects/footstep_spawner.gd")

## Modular sub-controllers managing specialized player sub-systems
var movement_ctrl: PlayerMovementController = PlayerMovementController.new()
var animator_ctrl: PlayerAnimator = PlayerAnimator.new()
var interaction_ctrl: PlayerInteractionHandler = PlayerInteractionHandler.new()
var flashlight_ctrl: FlashlightController = FlashlightController.new()
var light_adapter: DayNightLightAdapter = DayNightLightAdapter.new()
var footstep_spawner: FootstepSpawner = FootstepSpawner.new()

@export_group("Movement Settings")
@export var speed: float:
	get: return movement_ctrl.speed
	set(value): movement_ctrl.speed = value

@export var sprint_speed: float:
	get: return movement_ctrl.sprint_speed
	set(value): movement_ctrl.sprint_speed = value

@export var acceleration: float:
	get: return movement_ctrl.acceleration
	set(value): movement_ctrl.acceleration = value

@export var friction: float:
	get: return movement_ctrl.friction
	set(value): movement_ctrl.friction = value

@export var is_running: bool:
	get: return movement_ctrl.is_running
	set(value): movement_ctrl.is_running = value

var touch_movement_vector: Vector2:
	get: return movement_ctrl.touch_movement_vector
	set(value): movement_ctrl.touch_movement_vector = value

@export var snap_to_8_directions: bool:
	get: return movement_ctrl.snap_to_8_directions
	set(value): movement_ctrl.snap_to_8_directions = value

@export var isometric_controls: bool:
	get: return movement_ctrl.isometric_controls
	set(value): movement_ctrl.isometric_controls = value

@export var diagonal_buffer_time: float:
	get: return movement_ctrl.diagonal_buffer_time
	set(value): movement_ctrl.diagonal_buffer_time = value

var facing_direction: FacingDirection:
	get: return movement_ctrl.facing_direction
	set(value): movement_ctrl.facing_direction = value

@export_group("Day & Night Integration")
@export var day_night_cycle: DayNightCycle:
	get: return light_adapter.day_night_cycle
	set(value): light_adapter.bind_cycle(value)

@export var auto_circle_light: bool:
	get: return light_adapter.auto_circle_light
	set(value): light_adapter.auto_circle_light = value

@export var circle_light_energy: float:
	get: return light_adapter.circle_light_energy
	set(value): light_adapter.circle_light_energy = value

@export_group("Lighting Settings")
@export var circle_light_enabled: bool:
	get: return light_adapter.circle_light_enabled
	set(value): light_adapter.circle_light_enabled = value

@export var circle_light_color: Color:
	get: return light_adapter.circle_light_color
	set(value): light_adapter.circle_light_color = value

@export var flashlight_equipped: bool:
	get: return flashlight_ctrl.is_equipped
	set(value): flashlight_ctrl.is_equipped = value

@export var flashlight_on: bool:
	get: return flashlight_ctrl.is_on
	set(value): flashlight_ctrl.is_on = value

@export var flashlight_color: Color:
	get: return flashlight_ctrl.color
	set(value): flashlight_ctrl.color = value

@export var flashlight_shadow_enabled: bool:
	get: return flashlight_ctrl.shadow_enabled
	set(value): flashlight_ctrl.shadow_enabled = value

@export var flashlight_shadow_smooth: float:
	get: return flashlight_ctrl.shadow_smooth
	set(value): flashlight_ctrl.shadow_smooth = value

@export var player_glow_enabled: bool:
	get: return light_adapter.player_glow_enabled
	set(value): light_adapter.player_glow_enabled = value

@export var player_glow_energy: float:
	get: return light_adapter.player_glow_energy
	set(value): light_adapter.player_glow_energy = value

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

var _was_moving: bool = false


func _init() -> void:
	movement_ctrl.running_mode_toggled.connect(func(r: bool) -> void: running_mode_toggled.emit(r))
	interaction_ctrl.interacted.connect(_dispatch_interaction)
	interaction_ctrl.on_toggle_flashlight = toggle_flashlight
	interaction_ctrl.on_toggle_running = toggle_running_mode
	flashlight_ctrl.equipped_changed.connect(func(eq: bool) -> void: flashlight_equipped_changed.emit(eq))
	flashlight_ctrl.toggled.connect(func(on: bool) -> void: flashlight_toggled.emit(on))


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1

	flashlight_ctrl.setup(flashlight, facing_direction)
	animator_ctrl.setup(animated_sprite)

	var cycle: DayNightCycle = light_adapter.day_night_cycle
	if cycle == null:
		cycle = NodeUtils.find_day_night_cycle(self)
	light_adapter.setup(circle_light, player_glow, cycle, self)

	_update_animation(false)


func _unhandled_input(event: InputEvent) -> void:
	interaction_ctrl.handle_input(event, get_viewport())


func _physics_process(delta: float) -> void:
	var input_vector := movement_ctrl.get_movement_input()
	var is_moving := input_vector != Vector2.ZERO

	if is_moving:
		movement_ctrl.update_facing_direction(input_vector, delta, _was_moving)
	else:
		movement_ctrl.on_movement_stopped(delta)

	_was_moving = is_moving
	velocity = movement_ctrl.calculate_velocity(velocity, input_vector, delta)
	animator_ctrl.update_animation(facing_direction, is_moving, is_running, speed, sprint_speed, movement_ctrl.is_crouching)
	flashlight_ctrl.update_transform(delta, facing_direction)
	move_and_slide()
	footstep_spawner.process_steps(self, is_running, Direction8.to_vector(facing_direction))


## Movement API & wrappers
func _get_movement_input() -> Vector2: return movement_ctrl.get_movement_input()
func _apply_movement(input_vector: Vector2, delta: float) -> void:
	velocity = movement_ctrl.calculate_velocity(velocity, input_vector, delta)
func _update_facing_direction(input_vector: Vector2, delta: float) -> void:
	movement_ctrl.update_facing_direction(input_vector, delta, _was_moving)
func _on_movement_stopped(delta: float) -> void:
	movement_ctrl.on_movement_stopped(delta)
func toggle_running_mode() -> void: movement_ctrl.toggle_running()
func set_running_mode(enabled: bool) -> void: movement_ctrl.is_running = enabled
func is_running_mode_active() -> bool: return movement_ctrl.is_running
func _is_sprinting() -> bool: return movement_ctrl.is_running

## Interaction API
func _dispatch_interaction() -> void:
	var parent := get_parent()
	var menu := parent.get_node_or_null("PlaymateMenu") if parent != null else null
	if menu != null and menu.try_open():
		return
	interacted.emit()


func interact() -> void: interaction_ctrl.interact()

## Stealth & Concealment API
## Tracks whether the player is currently concealed inside a hiding bush
@export var is_hidden: bool = false

## Sets player concealment state when entering or exiting hiding bushes
func set_concealed(hidden: bool) -> void:
	is_hidden = hidden

## Flashlight API
func toggle_flashlight() -> void: flashlight_ctrl.toggle()
func set_flashlight_on(turn_on: bool) -> void: flashlight_ctrl.is_on = turn_on
func equip_flashlight(equipped: bool = true) -> void: flashlight_ctrl.is_equipped = equipped
func unequip_flashlight() -> void: equip_flashlight(false)
func is_flashlight_equipped() -> bool: return flashlight_ctrl.is_equipped
func is_flashlight_on() -> bool: return flashlight_ctrl.is_equipped and flashlight_ctrl.is_on
func _update_flashlight_transform(delta: float, snap_immediate: bool = false) -> void:
	flashlight_ctrl.update_transform(delta, facing_direction, snap_immediate)
func _update_flashlight_visibility() -> void: flashlight_ctrl._update_visibility()

## Lighting & Glow API
func toggle_circle_light() -> void: set_circle_light_on(not circle_light_enabled)
func set_circle_light_on(turn_on: bool) -> void: _set_circle_light_visible(turn_on, false)
func is_circle_light_on() -> bool: return circle_light_enabled
func _set_circle_light_visible(vis: bool, immediate: bool = false) -> void:
	light_adapter.set_circle_light_visible(vis, immediate)

func toggle_player_glow() -> void: set_player_glow_on(not player_glow_enabled)
func set_player_glow_on(turn_on: bool) -> void: player_glow_enabled = turn_on
func is_player_glow_on() -> bool: return player_glow_enabled

## Animation & Direction API
func _get_direction_angle(direction: FacingDirection) -> float: return Direction8.to_angle(direction)
func _update_animation(is_moving: bool) -> void:
	animator_ctrl.update_animation(facing_direction, is_moving, is_running, speed, sprint_speed, movement_ctrl.is_crouching)
func _resolve_animation_name(direction: FacingDirection, is_moving: bool) -> String:
	return animator_ctrl.resolve_animation_name(direction, is_moving)

class_name FlashlightController
extends RefCounted

## Controller managing flashlight aiming, beam rotation, dynamic shadows, and power state.
##
## Offloads flashlight aiming mathematics and PointLight2D transform updates from the Player
## character kinematic controller while preserving responsive direction tracking and smooth sweeps.

signal equipped_changed(is_equipped: bool)
signal toggled(is_on: bool)

## Node reference to the flashlight PointLight2D.
var light: PointLight2D

## Whether the flashlight is currently equipped.
var is_equipped: bool = true:
	set(value):
		is_equipped = value
		_update_visibility()
		equipped_changed.emit(is_equipped)

## Whether the flashlight beam is powered on.
var locked := false:
	set(value):
		locked = value
		if locked: is_on = false

var is_on: bool = false:
	set(value):
		is_on = value and not locked
		_update_visibility()
		toggled.emit(is_on)

## Color tint of the flashlight beam.
var color: Color = Color(1.0, 0.94, 0.78, 1.0):
	set(value):
		color = value
		if light != null:
			light.color = color

## Whether the flashlight casts dynamic 2D shadows.
var shadow_enabled: bool = true:
	set(value):
		shadow_enabled = value
		if light != null:
			light.shadow_enabled = shadow_enabled

## Soft shadow blur amount for the flashlight (PCF5 filter).
var shadow_smooth: float = 2.0:
	set(value):
		shadow_smooth = value
		if light != null:
			light.shadow_filter_smooth = shadow_smooth

## When enabled, smoothly sweeps the flashlight beam towards the target direction.
var smooth_rotation: bool = true

## Angular rotation speed factor when smoothing the beam.
var rotation_speed: float = 18.0

## Pivot origin relative to player root (torso / hand height).
var pivot: Vector2 = Vector2(0, -14)

## Distance in pixels from the pivot origin to the flashlight bulb.
var hand_distance: float = 12.0

## Texture offset aligning the tip of the flashlight beam cone to the bulb origin.
var beam_offset: Vector2 = Vector2(138.5, 9.0)

var current_angle: float = 0.0


## Initializes the controller with the PointLight2D node instance.
func setup(flashlight_node: PointLight2D, initial_direction: Direction8.FacingDirection) -> void:
	light = flashlight_node
	if light == null:
		return

	light.color = color
	light.show_behind_parent = true
	light.z_index = -1
	light.offset = beam_offset
	light.shadow_enabled = shadow_enabled
	light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	light.shadow_filter_smooth = shadow_smooth

	current_angle = Direction8.to_angle(initial_direction)
	update_transform(0.0, initial_direction, true)
	_update_visibility()


## Toggles the beam on or off if equipped.
func toggle() -> void:
	if not is_equipped or locked:
		return
	is_on = not is_on


## Updates PointLight2D position and rotation to track the player's 8-way facing direction.
func update_transform(delta: float, direction: Direction8.FacingDirection, snap_immediate: bool = false) -> void:
	if light == null:
		return

	var target_angle := Direction8.to_angle(direction)
	if smooth_rotation and not snap_immediate:
		current_angle = lerp_angle(current_angle, target_angle, rotation_speed * delta)
	else:
		current_angle = target_angle

	light.rotation = current_angle
	light.position = pivot + Vector2(hand_distance, 0.0).rotated(current_angle)
	light.offset = beam_offset
	light.show_behind_parent = true
	light.z_index = -1


func _update_visibility() -> void:
	if light != null:
		light.enabled = is_equipped and is_on

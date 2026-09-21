class_name Player
extends CharacterBody2D

## Player controller for top-down / isometric 2D gameplay.
## Handles full 8-way directional movement and facing, smooth acceleration/friction,
## sprite animation playback with graceful fallbacks for missing assets, and standard input mappings.

## Emitted when the flashlight equipped state changes.
signal flashlight_equipped_changed(is_equipped: bool)

## Emitted when the flashlight beam is toggled on or off.
signal flashlight_toggled(is_on: bool)

@export_group("Lighting References")
## Directional flashlight PointLight2D cone node.
@onready var flashlight: PointLight2D = $flashlight

## Ambient circular PointLight2D node providing base visibility on the ground around the player.
@onready var circle_light: PointLight2D = $PointLight2D

## Dedicated subtle PointLight2D that illuminates the player figure in pitch dark environments.
@onready var player_glow: PointLight2D = $PlayerGlow

@export_group("Lighting Settings")
## Whether the ambient circle light around the player is active.
@export var circle_light_enabled: bool = true:
	set(value):
		circle_light_enabled = value
		if circle_light != null:
			circle_light.enabled = circle_light_enabled

## Color tint for the ground circle light around the player's feet.
@export var circle_light_color: Color = Color(0.98, 0.94, 0.82, 0.85):
	set(value):
		circle_light_color = value
		if circle_light != null:
			circle_light.color = circle_light_color

## Whether the player currently has the flashlight equipped in their hands.
## When unequipped, the beam cannot be turned on and any active light turns off.
@export var flashlight_equipped: bool = true:
	set(value):
		flashlight_equipped = value
		_update_flashlight_visibility()
		flashlight_equipped_changed.emit(flashlight_equipped)

## Whether the flashlight beam is turned on.
@export var flashlight_on: bool = true:
	set(value):
		flashlight_on = value
		_update_flashlight_visibility()
		flashlight_toggled.emit(flashlight_on)

## Color tint of the flashlight beam, calibrated for realistic nocturnal incandescent/warm LED illumination.
@export var flashlight_color: Color = Color(1.0, 0.94, 0.78, 1.0):
	set(value):
		flashlight_color = value
		if flashlight != null:
			flashlight.color = flashlight_color

## Whether the subtle figure glow on the player is active, keeping the player visible in 100% dark CanvasModulate.
@export var player_glow_enabled: bool = true:
	set(value):
		player_glow_enabled = value
		if player_glow != null:
			player_glow.enabled = player_glow_enabled

## Energy intensity of the player figure glow.
@export var player_glow_energy: float = 0.45:
	set(value):
		player_glow_energy = value
		if player_glow != null:
			player_glow.energy = player_glow_energy

## Color tint of the player figure glow.
@export var player_glow_color: Color = Color(0.90, 0.92, 0.96, 1.0):
	set(value):
		player_glow_color = value
		if player_glow != null:
			player_glow.color = player_glow_color

## When enabled, smoothly sweeps the flashlight beam towards the player's facing direction.
@export var smooth_flashlight_rotation: bool = true

## Angular rotation speed factor when smoothing the flashlight beam.
@export var flashlight_rotation_speed: float = 18.0

## Pivot origin relative to player root for flashlight beam rotation (torso / hand height).
@export var flashlight_pivot: Vector2 = Vector2(0, -14)

## Local offset of the flashlight node when facing East (0 radians).
@export var flashlight_east_offset: Vector2 = Vector2(146, 9)

## Current angle in radians of the flashlight beam.
var _current_flashlight_angle: float = 0.0


## Enumeration representing the 8 possible facing directions.
## Aligns with standard 8-way sprite sets and cardinal/ordinal compass points.
enum FacingDirection {
	EAST,
	SOUTH_EAST,
	SOUTH,
	SOUTH_WEST,
	WEST,
	NORTH_WEST,
	NORTH,
	NORTH_EAST,
}

@export_group("Movement Settings")
## Normal walking speed in pixels per second.
@export var speed: float = 120.0

## Acceleration rate when speeding up or switching directions.
## Higher values give more responsive, instantaneous control.
@export var acceleration: float = 900.0

## Deceleration rate when releasing movement keys.
## Prevents abrupt jarring stops while remaining responsive.
@export var friction: float = 1200.0

## Optional sprint speed when holding the sprint key (Shift) or gamepad sprint button.
@export var sprint_speed: float = 200.0

## When enabled, snaps analog stick movement vector to the nearest of 8 discrete directions.
@export var snap_to_8_directions: bool = false

## When enabled, rotates input axes by 45 degrees to align with 2:1 isometric tiles.
## When false (default), movement is standard intuitive screen-space (W=up, S=down, etc.).
@export var isometric_controls: bool = false

## Buffer duration in seconds to preserve diagonal facing when releasing movement keys or stick.
## When releasing diagonal movement, one input axis almost always releases slightly earlier than the other.
## This buffer ensures intentional diagonal direction is preserved into idle rather than snapping cardinal.
@export var diagonal_buffer_time: float = 0.12

@export_group("References")
## Node reference to the player's AnimatedSprite2D.
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

## Current 8-way facing direction, defaults to SOUTH_EAST to match isometric resting stance.
var facing_direction: FacingDirection = FacingDirection.SOUTH_EAST

## Tracks the most recent diagonal facing direction while moving.
var _last_diagonal_direction: FacingDirection = FacingDirection.SOUTH_EAST

## Time elapsed in seconds since diagonal movement was last active.
var _time_since_diagonal_input: float = 999.0

## Pending cardinal direction waiting for the diagonal release buffer to expire.
var _pending_cardinal_direction: FacingDirection = FacingDirection.SOUTH

## Timer tracking how long the current cardinal input has been held after moving diagonally.
var _cardinal_hold_timer: float = 0.0

## Tracks whether the player was moving in the previous physics frame.
var _was_moving: bool = false


func _ready() -> void:
	# Ensure fallback actions exist in InputMap in case project settings are modified
	_ensure_input_fallbacks()
	# Initialize ground circle light around player's feet
	if circle_light != null:
		circle_light.enabled = circle_light_enabled
		circle_light.color = circle_light_color
		circle_light.show_behind_parent = true
		circle_light.z_index = -1
	# Initialize player figure glow so player remains visible in 100% dark CanvasModulate
	if player_glow != null:
		player_glow.enabled = player_glow_enabled
		player_glow.energy = player_glow_energy
		player_glow.color = player_glow_color
	# Initialize flashlight beam orientation, color, and power state
	if flashlight != null:
		flashlight.color = flashlight_color
		flashlight.show_behind_parent = true
		flashlight.z_index = -1
	_current_flashlight_angle = _get_direction_angle(facing_direction)
	_update_flashlight_transform(0.0, true)
	_update_flashlight_visibility()
	# Start with default idle animation
	_update_animation(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_flashlight"):
		toggle_flashlight()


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
	_update_flashlight_transform(delta)
	move_and_slide()



## Gathers normalized directional input from input actions with fallback to UI actions.
## Handles circular deadzones, optional 8-way snapping, and isometric coordinate projection.
func _get_movement_input() -> Vector2:
	# Standard Godot 4 directional vector with circular deadzone handling
	var raw_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Fallback to default ui_* actions if custom move_* actions have no input
	if raw_input == Vector2.ZERO:
		raw_input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	# Optional snapping of analog stick input to strict 8-directional angles
	if snap_to_8_directions and raw_input != Vector2.ZERO:
		var snapped_angle: float = round(raw_input.angle() / (PI / 4.0)) * (PI / 4.0)
		raw_input = Vector2.from_angle(snapped_angle) * raw_input.length()

	# Rotate movement vector for 2:1 isometric grid projection if enabled
	if isometric_controls and raw_input != Vector2.ZERO:
		var iso_x := raw_input.x - raw_input.y
		var iso_y := (raw_input.x + raw_input.y) * 0.5
		return Vector2(iso_x, iso_y).normalized()

	return raw_input


## Returns whether sprint input is active via standard "sprint" action or Shift key.
func _is_sprinting() -> bool:
	return Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)


## Smoothly accelerates or decelerates velocity toward the target velocity.
func _apply_movement(input_vector: Vector2, delta: float) -> void:
	var target_speed := sprint_speed if _is_sprinting() else speed
	var target_velocity := input_vector * target_speed

	if input_vector != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


## Returns true if the specified direction is one of the four diagonals (NE, SE, SW, NW).
func _is_diagonal_direction(direction: FacingDirection) -> bool:
	return direction == FacingDirection.SOUTH_EAST \
		or direction == FacingDirection.SOUTH_WEST \
		or direction == FacingDirection.NORTH_WEST \
		or direction == FacingDirection.NORTH_EAST


## Converts a directional vector into the nearest 8-way FacingDirection enum value.
func _direction_from_vector(vector: Vector2) -> FacingDirection:
	var angle := vector.angle()
	var octant := posmod(int(round(angle / (PI / 4.0))), 8)
	match octant:
		0:
			return FacingDirection.EAST
		1:
			return FacingDirection.SOUTH_EAST
		2:
			return FacingDirection.SOUTH
		3:
			return FacingDirection.SOUTH_WEST
		4:
			return FacingDirection.WEST
		5:
			return FacingDirection.NORTH_WEST
		6:
			return FacingDirection.NORTH
		7:
			return FacingDirection.NORTH_EAST
		_:
			return FacingDirection.SOUTH_EAST


## Resolves input vector into an 8-way facing direction using 45-degree angular sectors.
## Includes an intelligent buffer window to prevent asynchronous key release (e.g. releasing W and D)
## or stick springback from inadvertently snapping the character to an up/down/left/right cardinal direction before idling.
func _update_facing_direction(input_vector: Vector2, delta: float) -> void:
	if input_vector == Vector2.ZERO:
		return

	var target_dir := _direction_from_vector(input_vector)

	if _is_diagonal_direction(target_dir):
		# When moving diagonally, update immediately and reset cardinal transition buffers
		facing_direction = target_dir
		_last_diagonal_direction = target_dir
		_time_since_diagonal_input = 0.0
		_cardinal_hold_timer = 0.0
	else:
		# Input is a cardinal direction (East, South, West, North)
		_time_since_diagonal_input += delta

		# If transitioning from active diagonal movement, buffer the cardinal change.
		# This prevents accidental cardinal snap when human fingers release two diagonal keys a few milliseconds apart.
		if _is_diagonal_direction(facing_direction) and _was_moving:
			if _pending_cardinal_direction != target_dir:
				_pending_cardinal_direction = target_dir
				_cardinal_hold_timer = 0.0

			_cardinal_hold_timer += delta
			if _cardinal_hold_timer >= diagonal_buffer_time:
				facing_direction = target_dir
		else:
			# Not coming from active diagonal movement; transition immediately
			facing_direction = target_dir
			_cardinal_hold_timer = 0.0


## Handles facing direction persistence when all directional inputs are released.
## If the player stopped shortly after moving diagonally, ensures the diagonal idle is preserved.
func _on_movement_stopped(delta: float) -> void:
	_time_since_diagonal_input += delta
	# If input was released within the diagonal release grace window, restore the diagonal facing
	# so the character idles in the intended diagonal direction rather than a transient cardinal release frame.
	if _time_since_diagonal_input <= (diagonal_buffer_time + 0.05):
		facing_direction = _last_diagonal_direction
	_cardinal_hold_timer = 0.0


## Plays the corresponding walk or idle animation based on movement state and facing direction.
func _update_animation(is_moving: bool) -> void:
	if animated_sprite == null:
		return

	var target_animation := _resolve_animation_name(facing_direction, is_moving)
	if target_animation != "" and animated_sprite.animation != target_animation:
		animated_sprite.play(target_animation)


## Resolves available animation name in SpriteFrames, falling back gracefully if assets are missing.
func _resolve_animation_name(direction: FacingDirection, is_moving: bool) -> String:
	var frames: SpriteFrames = animated_sprite.sprite_frames
	if frames == null:
		return ""

	var primary_prefix := _get_direction_prefix(direction)
	var alt_prefix := _get_alternate_prefix(direction)
	var suffix := "_walk" if is_moving else "_idle"

	# 1. Primary animation name check (e.g. "east_south_walk", "east_south_idle")
	if _has_valid_animation(frames, primary_prefix + suffix):
		return primary_prefix + suffix

	# 2. Alternate naming convention check (e.g. "south_east_walk")
	if alt_prefix != "" and _has_valid_animation(frames, alt_prefix + suffix):
		return alt_prefix + suffix

	# 3. Graceful fallback when assets are not yet imported
	if is_moving:
		# Fall back to dominant cardinal walk animation if available and has frames
		var cardinal_prefix := _get_cardinal_fallback_prefix(direction)
		if _has_valid_animation(frames, cardinal_prefix + "_walk"):
			return cardinal_prefix + "_walk"
		# Or fall back to diagonal idle animation to preserve facing direction
		if _has_valid_animation(frames, primary_prefix + "_idle"):
			return primary_prefix + "_idle"
		if alt_prefix != "" and _has_valid_animation(frames, alt_prefix + "_idle"):
			return alt_prefix + "_idle"
	else:
		# Fall back to cardinal idle if diagonal idle is ever missing
		var cardinal_prefix := _get_cardinal_fallback_prefix(direction)
		if _has_valid_animation(frames, cardinal_prefix + "_idle"):
			return cardinal_prefix + "_idle"

	return ""


## Helper checking if an animation exists in SpriteFrames and has at least one valid frame.
func _has_valid_animation(frames: SpriteFrames, anim_name: String) -> bool:
	return frames.has_animation(anim_name) and frames.get_frame_count(anim_name) > 0


## Returns the primary sprite animation prefix for a given direction matching spritesheet naming.
func _get_direction_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.EAST:
			return "east"
		FacingDirection.SOUTH_EAST:
			return "east_south"
		FacingDirection.SOUTH:
			return "south"
		FacingDirection.SOUTH_WEST:
			return "west_south"
		FacingDirection.WEST:
			return "west"
		FacingDirection.NORTH_WEST:
			return "west_north"
		FacingDirection.NORTH:
			return "north"
		FacingDirection.NORTH_EAST:
			return "east_north"
		_:
			return "south"


## Returns alternative naming convention prefix (e.g. south_east vs east_south).
func _get_alternate_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.SOUTH_EAST:
			return "south_east"
		FacingDirection.SOUTH_WEST:
			return "south_west"
		FacingDirection.NORTH_WEST:
			return "north_west"
		FacingDirection.NORTH_EAST:
			return "north_east"
		_:
			return ""


## Returns a cardinal direction fallback if a diagonal animation is missing.
func _get_cardinal_fallback_prefix(direction: FacingDirection) -> String:
	match direction:
		FacingDirection.EAST:
			return "east"
		FacingDirection.SOUTH_EAST:
			return "south"
		FacingDirection.SOUTH:
			return "south"
		FacingDirection.SOUTH_WEST:
			return "south"
		FacingDirection.WEST:
			return "west"
		FacingDirection.NORTH_WEST:
			return "north"
		FacingDirection.NORTH:
			return "north"
		FacingDirection.NORTH_EAST:
			return "north"
		_:
			return "south"


## Toggles the flashlight beam on or off, provided it is equipped.
func toggle_flashlight() -> void:
	if not flashlight_equipped:
		return
	set_flashlight_on(not flashlight_on)


## Sets the flashlight beam power state (on or off).
func set_flashlight_on(turn_on: bool) -> void:
	flashlight_on = turn_on


## Equips or unequips the flashlight.
## When unequipped, the flashlight beam is automatically powered off.
func equip_flashlight(equipped: bool = true) -> void:
	flashlight_equipped = equipped


## Unequips the flashlight and turns off the beam.
func unequip_flashlight() -> void:
	equip_flashlight(false)


## Returns whether the flashlight is currently equipped.
func is_flashlight_equipped() -> bool:
	return flashlight_equipped


## Returns whether the flashlight beam is actively lit.
func is_flashlight_on() -> bool:
	return flashlight_equipped and flashlight_on


## Toggles the ambient circle light around the player.
func toggle_circle_light() -> void:
	set_circle_light_on(not circle_light_enabled)


## Sets the ambient circle light state.
func set_circle_light_on(turn_on: bool) -> void:
	circle_light_enabled = turn_on


## Returns whether the ambient circle light is enabled.
func is_circle_light_on() -> bool:
	return circle_light_enabled


## Toggles the subtle player figure glow illumination.
func toggle_player_glow() -> void:
	set_player_glow_on(not player_glow_enabled)


## Sets the player figure glow illumination state.
func set_player_glow_on(turn_on: bool) -> void:
	player_glow_enabled = turn_on


## Returns whether the player figure glow illumination is enabled.
func is_player_glow_on() -> bool:
	return player_glow_enabled


## Updates the enabled property on the PointLight2D node based on equip and power states.
func _update_flashlight_visibility() -> void:
	if flashlight != null:
		flashlight.enabled = flashlight_equipped and flashlight_on


## Returns the beam angle in radians for a given 8-way FacingDirection.
func _get_direction_angle(direction: FacingDirection) -> float:
	match direction:
		FacingDirection.EAST:
			return 0.0
		FacingDirection.SOUTH_EAST:
			return PI * 0.25
		FacingDirection.SOUTH:
			return PI * 0.5
		FacingDirection.SOUTH_WEST:
			return PI * 0.75
		FacingDirection.WEST:
			return PI
		FacingDirection.NORTH_WEST:
			return -PI * 0.75
		FacingDirection.NORTH:
			return -PI * 0.5
		FacingDirection.NORTH_EAST:
			return -PI * 0.25
		_:
			return 0.0


## Updates the flashlight position and rotation to align with the player's facing direction.
## If snap_immediate is true (e.g. during _ready), angle interpolation is skipped.
## Ensures the light is rendered below the player sprite (z_index = -1, show_behind_parent = true).
func _update_flashlight_transform(delta: float, snap_immediate: bool = false) -> void:
	if flashlight == null:
		return

	var target_angle := _get_direction_angle(facing_direction)
	if smooth_flashlight_rotation and not snap_immediate:
		_current_flashlight_angle = lerp_angle(_current_flashlight_angle, target_angle, flashlight_rotation_speed * delta)
	else:
		_current_flashlight_angle = target_angle

	flashlight.rotation = _current_flashlight_angle
	flashlight.position = flashlight_pivot + flashlight_east_offset.rotated(_current_flashlight_angle)
	flashlight.show_behind_parent = true
	flashlight.z_index = -1


## Failsafe method ensuring standard WASD, Arrow keys, Gamepad, Sprint, and Flashlight mappings exist in InputMap.
func _ensure_input_fallbacks() -> void:
	var key_mappings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"toggle_flashlight": [KEY_F],
	}

	for action in key_mappings:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.5)

		for key_code in key_mappings[action]:
			var exists := false
			for ev in InputMap.action_get_events(action):
				if ev is InputEventKey and (ev.physical_keycode == key_code or ev.keycode == key_code):
					exists = true
					break
			if not exists:
				var event := InputEventKey.new()
				event.physical_keycode = key_code
				InputMap.action_add_event(action, event)

	_ensure_joypad_fallbacks()


## Helper ensuring joypad stick, D-pad, and button mappings exist on actions.
func _ensure_joypad_fallbacks() -> void:
	var joy_configs := {
		"move_left": [
			{"type": "motion", "axis": JOY_AXIS_LEFT_X, "value": -1.0},
			{"type": "button", "button": JOY_BUTTON_DPAD_LEFT}
		],
		"move_right": [
			{"type": "motion", "axis": JOY_AXIS_LEFT_X, "value": 1.0},
			{"type": "button", "button": JOY_BUTTON_DPAD_RIGHT}
		],
		"move_up": [
			{"type": "motion", "axis": JOY_AXIS_LEFT_Y, "value": -1.0},
			{"type": "button", "button": JOY_BUTTON_DPAD_UP}
		],
		"move_down": [
			{"type": "motion", "axis": JOY_AXIS_LEFT_Y, "value": 1.0},
			{"type": "button", "button": JOY_BUTTON_DPAD_DOWN}
		],
		"sprint": [
			{"type": "button", "button": JOY_BUTTON_B},
			{"type": "button", "button": JOY_BUTTON_LEFT_STICK}
		],
		"toggle_flashlight": [
			{"type": "button", "button": JOY_BUTTON_Y},
			{"type": "button", "button": JOY_BUTTON_X}
		]
	}

	for action in joy_configs:
		for cfg in joy_configs[action]:
			if cfg["type"] == "motion":
				var has_motion := false
				for ev in InputMap.action_get_events(action):
					if ev is InputEventJoypadMotion and ev.axis == cfg["axis"] and is_equal_approx(signf(ev.axis_value), signf(cfg["value"])):
						has_motion = true
						break
				if not has_motion:
					var motion_ev := InputEventJoypadMotion.new()
					motion_ev.axis = cfg["axis"]
					motion_ev.axis_value = cfg["value"]
					InputMap.action_add_event(action, motion_ev)
			elif cfg["type"] == "button":
				var has_button := false
				for ev in InputMap.action_get_events(action):
					if ev is InputEventJoypadButton and ev.button_index == cfg["button"]:
						has_button = true
						break
				if not has_button:
					var btn_ev := InputEventJoypadButton.new()
					btn_ev.button_index = cfg["button"]
					InputMap.action_add_event(action, btn_ev)

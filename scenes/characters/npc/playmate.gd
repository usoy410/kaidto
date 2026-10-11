class_name Playmate
extends CharacterBody2D

## Playmate NPC Controller for Project Kaidto.
##
## Reuses the player's 8-directional character_1 spritesheet with customizable CanvasItem
## color modulation (tint) for rapid, asset-efficient prototyping of barrio friends
## (Jun-jun, Carlo, Maya). Supports autonomous steering, 8-way directional animations,
## Taguan stealth states, and tactile nametag rendering.

## Emitted when the playmate reaches their assigned target position.
signal reached_target(target: Vector2)

## Emitted when the playmate's Taguan gameplay state changes.
signal taguan_state_changed(new_state: TaguanState)

## Emitted when concealment state changes (entering/exiting hiding bush).
signal concealment_changed(is_hidden: bool)

## Preset archetypes for the core Batang 90s barrio playmates.
enum Archetype {
	CUSTOM,
	JUN_JUN,
	CARLO,
	MAYA,
}

## Taguan (Hide & Seek) minigame role and lifecycle states.
enum TaguanState {
	IDLE,
	HIDING,
	HIDDEN,
	RUNNING_TO_BASE,
	SAVED,
	CAUGHT,
	TAYA,
}

## Preset personality archetype. Setting this applies default name and color.
@export var archetype: Archetype = Archetype.JUN_JUN:
	set(value):
		archetype = value
		_apply_archetype_preset()

## Display name of the playmate shown in dialogue and floating nametags.
@export var playmate_name: String = "Jun-jun"

## Visual modulate tint applied to the AnimatedSprite2D to differentiate playmates.
@export var playmate_color: Color = Color(1.2, 0.65, 0.45, 1.0):
	set(value):
		playmate_color = value
		if animated_sprite != null:
			animated_sprite.modulate = playmate_color

## Standard walking speed in pixels per second.
@export var walk_speed: float = 120.0

## Sprint speed used when dashing for base or fleeing.
@export var sprint_speed: float = 200.0

## Kinematic acceleration rate in pixels per second squared.
@export var acceleration: float = 1200.0

## Kinematic friction deceleration rate in pixels per second squared.
@export var friction: float = 1400.0

## Distance tolerance in pixels to consider the target reached.
@export var arrival_tolerance: float = 10.0

## Whether to render the floating retro nametag above the character.
@export var show_nametag: bool = true:
	set(value):
		show_nametag = value
		if nametag_label != null:
			nametag_label.visible = show_nametag

## Current facing direction using shared Direction8 math.
var facing_direction: Direction8.FacingDirection = Direction8.FacingDirection.SOUTH

## Target world position the playmate is navigating towards.
var target_position: Vector2 = Vector2.ZERO

## Whether active autonomous movement towards target_position is enabled.
var has_target: bool = false

## Whether the playmate is currently sprinting.
var is_sprinting: bool = false

## Concealment flag (true if inside a HidingBush or full shadow occlusion).
var is_hidden: bool = false

## Current minigame state in Taguan.
var taguan_state: TaguanState = TaguanState.IDLE:
	set(value):
		if taguan_state != value:
			taguan_state = value
			_update_vision_cone_state()
			taguan_state_changed.emit(taguan_state)

## Reference to the main AnimatedSprite2D node.
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

## Reference to the CollisionShape2D node.
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

## Reference to the floating nametag Label.
@onready var nametag_label: Label = $Nametag

## Reference to the optional child SeekerVisionCone node.
@onready var vision_cone: Node2D = get_node_or_null("SeekerVisionCone")

## Reference to the child PlaymateInteractor node.
@onready var interactor: Area2D = get_node_or_null("PlaymateInteractor")

## Reference to the child PlaymateWanderController node.
@onready var wander_controller: Node2D = get_node_or_null("PlaymateWanderController")

## Whether this playmate has been invited to play Taguan.
var is_invited: bool:
	get:
		if interactor != null:
			return interactor.is_invited
		return _is_invited
	set(value):
		_is_invited = value
		if interactor != null:
			interactor.is_invited = value

var _is_invited: bool = false


func _ready() -> void:
	# Ensure Y-sorting is enabled on the character root for natural 2.5D layering
	y_sort_enabled = true
	collision_layer = 2
	collision_mask = 1
	add_to_group("hiders")
	add_to_group("playmates")
	_ensure_node_references()
	_apply_archetype_preset()
	_update_visuals()
	_update_vision_cone_state()
	_setup_lighting()


## Ensures child node references are initialized even if accessed before full tree entrance.
func _ensure_node_references() -> void:
	if animated_sprite == null:
		animated_sprite = get_node_or_null("AnimatedSprite2D")
	if collision_shape == null:
		collision_shape = get_node_or_null("CollisionShape2D")
	if nametag_label == null:
		nametag_label = get_node_or_null("Nametag")
	if vision_cone == null:
		vision_cone = get_node_or_null("SeekerVisionCone")
	if interactor == null:
		interactor = get_node_or_null("PlaymateInteractor")
	if wander_controller == null:
		wander_controller = get_node_or_null("PlaymateWanderController")


func _physics_process(delta: float) -> void:
	if has_target:
		_process_navigation(delta)
	else:
		_apply_friction(delta)

	move_and_slide()
	_update_animation()


## Commands the playmate to move towards a target global position.
func move_to(target: Vector2, sprint: bool = false) -> void:
	target_position = target
	has_target = true
	is_sprinting = sprint


## Immediately halts autonomous movement and begins decelerating.
func stop_movement() -> void:
	has_target = false
	is_sprinting = false


## Updates concealment status and adjusts sprite transparency for feedback.
func set_concealed(hidden: bool) -> void:
	if is_hidden == hidden:
		return
	is_hidden = hidden
	concealment_changed.emit(is_hidden)

	# Provide gentle visual alpha feedback when concealed inside a bush
	_ensure_node_references()
	if animated_sprite != null:
		var target_alpha := 0.65 if is_hidden else 1.0
		var tween := create_tween()
		tween.tween_property(animated_sprite, "self_modulate:a", target_alpha, 0.2)


## Steers the playmate towards target_position with acceleration and arrival checks.
func _process_navigation(delta: float) -> void:
	var current_pos: Vector2 = global_position if (global_position != Vector2.ZERO or position == Vector2.ZERO) else position
	var to_target := target_position - current_pos
	var distance := to_target.length()

	if distance <= arrival_tolerance:
		has_target = false
		velocity = Vector2.ZERO
		reached_target.emit(target_position)
		return

	var move_dir := to_target.normalized()
	facing_direction = Direction8.from_vector(move_dir)
	if vision_cone != null:
		vision_cone.align_to_direction(facing_direction)

	var speed := sprint_speed if is_sprinting else walk_speed
	var desired_velocity := move_dir * speed
	velocity = velocity.move_toward(desired_velocity, acceleration * delta)


## Updates visibility and processing of the SeekerVisionCone child node based on Taya role.
func _update_vision_cone_state() -> void:
	if vision_cone == null:
		vision_cone = get_node_or_null("SeekerVisionCone")
	if vision_cone != null:
		var is_taya := (taguan_state == TaguanState.TAYA)
		vision_cone.visible = is_taya
		vision_cone.set_physics_process(is_taya)
	_update_flashlight_state()


## Configures nocturnal flashlight on the NPC (feet light removed; flashlight only).
func _setup_lighting() -> void:
	var cycle := NodeUtils.find_day_night_cycle(self)
	if cycle != null:
		if not cycle.night_started.is_connected(_on_night_started):
			cycle.night_started.connect(_on_night_started)
		if not cycle.morning_started.is_connected(_on_morning_started):
			cycle.morning_started.connect(_on_morning_started)
	_update_flashlight_state()


func _on_night_started() -> void:
	_update_flashlight_state()


func _on_morning_started() -> void:
	_update_flashlight_state()


func _update_flashlight_state() -> void:
	_ensure_node_references()
	if vision_cone == null:
		return
	var fl: PointLight2D = vision_cone.get_node_or_null("Flashlight")
	if fl == null:
		return
	var cycle := NodeUtils.find_day_night_cycle(self)
	var is_night: bool = cycle.is_night() if cycle != null else true
	var should_illuminate: bool = (taguan_state == TaguanState.TAYA) or (is_night and is_invited)
	fl.enabled = should_illuminate


## Applies deceleration when the character is stopping or idle.
func _apply_friction(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, friction * delta)


## Resolves and plays the matching 8-direction walk or idle animation.
func _update_animation() -> void:
	_ensure_node_references()
	if animated_sprite == null or animated_sprite.sprite_frames == null:
		return

	var is_moving := velocity.length_squared() > 10.0
	var primary_prefix := Direction8.get_direction_prefix(facing_direction)
	var suffix := "_walk" if is_moving else "_idle"
	var anim_name := primary_prefix + suffix

	if animated_sprite.sprite_frames.has_animation(anim_name):
		if animated_sprite.animation != anim_name or not animated_sprite.is_playing():
			animated_sprite.play(anim_name)
	else:
		# Fallback to cardinal direction if diagonal frame is unavailable
		var cardinal_prefix := Direction8.get_cardinal_fallback_prefix(facing_direction)
		var fallback_anim := cardinal_prefix + suffix
		if animated_sprite.sprite_frames.has_animation(fallback_anim):
			if animated_sprite.animation != fallback_anim or not animated_sprite.is_playing():
				animated_sprite.play(fallback_anim)

	# Match animation speed to sprint factor
	animated_sprite.speed_scale = 1.35 if is_sprinting and is_moving else 1.0


## Applies preset color and name data when an archetype is selected.
func _apply_archetype_preset() -> void:
	match archetype:
		Archetype.JUN_JUN:
			playmate_name = "Jun-jun"
			playmate_color = Color(1.2, 0.65, 0.45, 1.0) # Terracotta Orange
			walk_speed = 125.0
			sprint_speed = 210.0
		Archetype.CARLO:
			playmate_name = "Carlo"
			playmate_color = Color(0.55, 0.85, 1.15, 1.0) # Sky Blue / Cyan
			walk_speed = 115.0
			sprint_speed = 195.0
		Archetype.MAYA:
			playmate_name = "Maya"
			playmate_color = Color(0.75, 1.1, 0.75, 1.0) # Fresh Mint / Lime
			walk_speed = 105.0
			sprint_speed = 175.0
		Archetype.CUSTOM:
			pass
	_update_visuals()


## Synchronizes color modulation and floating nametag display.
func _update_visuals() -> void:
	_ensure_node_references()
	if animated_sprite != null:
		animated_sprite.modulate = playmate_color
	if nametag_label != null:
		nametag_label.text = playmate_name
		nametag_label.visible = show_nametag

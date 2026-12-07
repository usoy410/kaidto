class_name Playmate
extends CharacterBody2D

## Playmate NPC Controller for Project Kaidto.
##
## Coordinates barrio playmates (Jun-jun, Carlo, Maya) via specialized sub-components:
## - PlaymateSteeringNavigator: Autonomous navigation, velocity smoothing, and arrival checks.
## - PlaymateArchetypeDirector: Personality archetypes, CanvasItem tinting, and nametags.
## - SeekerVisionCone: Nocturnal flashlight, line-of-sight raycasting, and stealth detection.
## - PlaymateInteractor: Proximity [E] prompts, Tagalog invitations, and dialogue bubbles.
## - PlaymateWanderController: Curiosity wander, barrio prop exploration, and companion travel.

const PlaymateSteeringNavigator = preload("res://scenes/characters/npc/components/playmate_steering_navigator.gd")
const PlaymateArchetypeDirector = preload("res://scenes/characters/npc/components/playmate_archetype_director.gd")
const FootstepSpawner = preload("res://scenes/effects/footstep_spawner.gd")

const Archetype = PlaymateArchetypeDirector.Archetype

## Emitted when the playmate reaches their assigned target position.
signal reached_target(target: Vector2)

## Emitted when the playmate's Taguan gameplay state changes.
signal taguan_state_changed(new_state: TaguanState)

## Emitted when concealment state changes (entering/exiting hiding bush).
signal concealment_changed(is_hidden: bool)

## Emitted when the playmate detects they are stuck against an obstacle.
signal stuck_detected(position: Vector2, normal: Vector2)

## Emitted when the playmate abandons a blocked target destination.
signal stuck_abandoned()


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

var navigator: PlaymateSteeringNavigator = PlaymateSteeringNavigator.new()
var archetype_director: PlaymateArchetypeDirector = PlaymateArchetypeDirector.new()
var footstep_spawner: FootstepSpawner = FootstepSpawner.new()

## Optional household owner for siblings sharing a home. Empty uses this playmate name.
@export var home_owner: String = ""

@export var archetype: Archetype:
	get: return archetype_director.archetype
	set(value):
		archetype_director.apply_archetype(value, navigator)
		_update_visuals()

@export var playmate_name: String:
	get: return archetype_director.playmate_name
	set(value): archetype_director.playmate_name = value

@export var playmate_color: Color:
	get: return archetype_director.playmate_color
	set(value):
		archetype_director.playmate_color = value
		if animated_sprite != null:
			animated_sprite.modulate = value

@export var walk_speed: float:
	get: return navigator.walk_speed
	set(value): navigator.walk_speed = value

@export var sprint_speed: float:
	get: return navigator.sprint_speed
	set(value): navigator.sprint_speed = value

@export var acceleration: float:
	get: return navigator.acceleration
	set(value): navigator.acceleration = value

@export var friction: float:
	get: return navigator.friction
	set(value): navigator.friction = value

@export var arrival_tolerance: float:
	get: return navigator.arrival_tolerance
	set(value): navigator.arrival_tolerance = value

## Custom set of locations for straight, purposive walking (if empty, uses barrio tour).
@export var patrol_locations: Array[Vector2]:
	get:
		if wander_controller != null and "patrol_locations" in wander_controller:
			return wander_controller.patrol_locations
		return _patrol_locations
	set(value):
		_patrol_locations = value
		if wander_controller != null and "patrol_locations" in wander_controller:
			wander_controller.patrol_locations = value

@export var show_nametag: bool:
	get: return archetype_director.show_nametag
	set(value):
		archetype_director.show_nametag = value
		if nametag_label != null:
			nametag_label.visible = value

var facing_direction: Direction8.FacingDirection:
	get: return navigator.facing_direction
	set(value): navigator.facing_direction = value

var target_position: Vector2:
	get: return navigator.target_position
	set(value): navigator.target_position = value

var has_target: bool:
	get: return navigator.has_target
	set(value): navigator.has_target = value

var is_sprinting: bool:
	get: return navigator.is_sprinting
	set(value): navigator.is_sprinting = value

## Crouch while settled in cover or approaching the last 80px of a hiding route.
## A crouched reposition keeps HIDDEN; a sprint transitions to RUNNING_TO_BASE.
var is_crouching: bool:
	get:
		return taguan_state == TaguanState.HIDDEN or (taguan_state == TaguanState.HIDING and has_target and global_position.distance_to(target_position) <= 80.0)

var is_hidden: bool = false

## Whether to render the whisker radar beams and obstacle hits for debugging (matching prototype).
@export var debug_draw_whiskers: bool = false:
	set(value):
		debug_draw_whiskers = value
		queue_redraw()

var steering_mode: PlaymateSteeringNavigator.SteeringMode:
	get: return navigator.steering_mode

var taguan_state: TaguanState = TaguanState.IDLE:
	set(value):
		if taguan_state != value:
			taguan_state = value
			_update_vision_cone_state()
			taguan_state_changed.emit(taguan_state)

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var nametag_label: Label = $Nametag
@onready var vision_cone: Node2D = get_node_or_null("SeekerVisionCone")
@onready var interactor: Area2D = get_node_or_null("PlaymateInteractor")
@onready var wander_controller: Node2D = get_node_or_null("PlaymateWanderController")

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
var _patrol_locations: Array[Vector2] = []


func clear_invitation() -> void:
	is_invited = false
	if wander_controller != null: wander_controller.cancel_peer_invitation()
	stop_movement()


func _init() -> void:
	navigator.reached_target.connect(func(pos: Vector2) -> void: reached_target.emit(pos))
	navigator.stuck_detected.connect(func(pos: Vector2, norm: Vector2) -> void: stuck_detected.emit(pos, norm))
	navigator.stuck_abandoned.connect(func() -> void: stuck_abandoned.emit())


func _ready() -> void:
	y_sort_enabled = true
	collision_layer = 2
	collision_mask = 1
	add_to_group("hiders")
	add_to_group("playmates")
	_ensure_node_references()
	if not _patrol_locations.is_empty() and wander_controller != null:
		wander_controller.patrol_locations = _patrol_locations
	_apply_archetype_preset()
	_update_visuals()
	_update_vision_cone_state()
	_setup_lighting()


func _ensure_node_references() -> void:
	if animated_sprite == null: animated_sprite = get_node_or_null("AnimatedSprite2D")
	if collision_shape == null: collision_shape = get_node_or_null("CollisionShape2D")
	if nametag_label == null: nametag_label = get_node_or_null("Nametag")
	if vision_cone == null: vision_cone = get_node_or_null("SeekerVisionCone")
	if interactor == null: interactor = get_node_or_null("PlaymateInteractor")
	if wander_controller == null: wander_controller = get_node_or_null("PlaymateWanderController")


func _physics_process(delta: float) -> void:
	navigator.is_crouching = is_crouching
	if has_target:
		_process_navigation(delta)
	else:
		_apply_friction(delta)

	move_and_slide()
	if get_slide_collision_count() > 0:
		navigator.obstacle_avoider.record_slide_collision(get_slide_collision(0))

	_update_animation()
	footstep_spawner.process_steps(self, is_sprinting, Direction8.to_vector(facing_direction))
	if debug_draw_whiskers:
		queue_redraw()


func move_to(target: Vector2, sprint: bool = false) -> void:
	if sprint and taguan_state == TaguanState.HIDDEN:
		taguan_state = TaguanState.RUNNING_TO_BASE
	navigator.is_crouching = is_crouching
	navigator.move_to(target, sprint)


## Commands the playmate to follow a target Node2D, maintaining a standoff distance (Follow state).
func follow_target(node: Node2D, standoff: float = 55.0, sprint: bool = false) -> void:
	navigator.follow_target(node, standoff, sprint)


## Commands the playmate to flee from a threat Node2D or global coordinate (Flee state).
func flee_from(threat: Variant, sprint: bool = true) -> void:
	navigator.flee_from(threat, sprint)


func stop_movement() -> void:
	navigator.stop_movement()


func set_concealed(hidden: bool) -> void:
	if is_hidden == hidden:
		return
	is_hidden = hidden
	concealment_changed.emit(is_hidden)
	_ensure_node_references()
	if animated_sprite != null:
		var target_alpha := 0.65 if is_hidden else 1.0
		var tween := create_tween()
		tween.tween_property(animated_sprite, "self_modulate:a", target_alpha, 0.2)


func _process_navigation(delta: float) -> void:
	var current_pos: Vector2 = global_position if (global_position != Vector2.ZERO or position == Vector2.ZERO) else position
	var space_state := get_world_2d().direct_space_state if (is_inside_tree() and get_world_2d() != null) else null
	var exclude_rids: Array[RID] = [get_rid()]
	var res := navigator.process_navigation(current_pos, velocity, delta, space_state, exclude_rids)
	velocity = res.velocity
	if vision_cone != null:
		vision_cone.align_to_direction(facing_direction)



func _apply_friction(delta: float) -> void:
	velocity = navigator.apply_friction(velocity, delta)


## Draws whisker radar rays and obstacle hit markers matching prototype visual guide.
func _draw() -> void:
	if not debug_draw_whiskers or navigator == null or navigator.obstacle_avoider == null:
		return
	var my_pos: Vector2 = global_position if (global_position != Vector2.ZERO or position == Vector2.ZERO) else position
	var whiskers := navigator.obstacle_avoider.get_debug_whiskers()
	for w in whiskers:
		var is_hit: bool = w.get("hit", false)
		var hit_world: Vector2 = w.get("hit_point", my_pos)
		var tip: Vector2 = hit_world - my_pos
		var color := Color(1.0, 0.35, 0.3, 0.9) if is_hit else Color(0.25, 0.65, 1.0, 0.8)
		draw_line(Vector2.ZERO, tip, color, 1.5)
		draw_circle(tip, 2.5, color)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			debug_draw_whiskers = not debug_draw_whiskers
			if vision_cone != null and "show_debug_los" in vision_cone:
				vision_cone.show_debug_los = debug_draw_whiskers


func _update_vision_cone_state() -> void:
	if vision_cone == null:
		vision_cone = get_node_or_null("SeekerVisionCone")
	if vision_cone != null:
		var is_taya := (taguan_state == TaguanState.TAYA)
		vision_cone.visible = is_taya
		vision_cone.set_physics_process(is_taya)
	_update_flashlight_state()


func _setup_lighting() -> void:
	var cycle := NodeUtils.find_day_night_cycle(self)
	if cycle != null:
		if not cycle.night_started.is_connected(_on_night_started):
			cycle.night_started.connect(_on_night_started)
		if not cycle.morning_started.is_connected(_on_morning_started):
			cycle.morning_started.connect(_on_morning_started)
	_update_flashlight_state()


func _on_night_started() -> void: _update_flashlight_state()
func _on_morning_started() -> void: _update_flashlight_state()


func _update_flashlight_state() -> void:
	_ensure_node_references()
	if vision_cone == null:
		return
	var fl: PointLight2D = vision_cone.get_node_or_null("Flashlight")
	if fl == null:
		return
	var cycle := NodeUtils.find_day_night_cycle(self)
	var is_night: bool = cycle.is_night() if cycle != null else true
	var is_hiding: bool = (taguan_state == TaguanState.HIDING or taguan_state == TaguanState.HIDDEN or taguan_state == TaguanState.RUNNING_TO_BASE or taguan_state == TaguanState.SAVED or taguan_state == TaguanState.CAUGHT)
	fl.enabled = (taguan_state == TaguanState.TAYA) or (is_night and is_invited and not is_hiding)


func _update_animation() -> void:
	_ensure_node_references()
	if animated_sprite == null or animated_sprite.sprite_frames == null:
		return

	if not GraphicsProfile.animate(self):
		animated_sprite.pause()
		return
	var is_moving := velocity.length_squared() > 10.0
	var primary_prefix := Direction8.get_direction_prefix(facing_direction)
	var suffix := ("_crouch_walk" if is_moving else "_crouch") if is_crouching else ("_walk" if is_moving else "_idle")
	var anim_name := primary_prefix + suffix

	if animated_sprite.sprite_frames.has_animation(anim_name):
		if animated_sprite.animation != anim_name or not animated_sprite.is_playing():
			animated_sprite.play(anim_name)
	else:
		var cardinal_prefix := Direction8.get_cardinal_fallback_prefix(facing_direction)
		var fallback_anim := cardinal_prefix + suffix
		if animated_sprite.sprite_frames.has_animation(fallback_anim):
			if animated_sprite.animation != fallback_anim or not animated_sprite.is_playing():
				animated_sprite.play(fallback_anim)

	animated_sprite.speed_scale = 1.35 if is_sprinting and is_moving else 1.0


func _apply_archetype_preset() -> void:
	archetype_director.apply_archetype(archetype, navigator)
	_update_visuals()
	if wander_controller != null and wander_controller.has_method("_assign_home_house"):
		wander_controller._assign_home_house()


func _update_visuals() -> void:
	_ensure_node_references()
	archetype_director.sync_visuals(animated_sprite, nametag_label)

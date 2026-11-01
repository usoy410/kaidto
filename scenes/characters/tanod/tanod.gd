class_name TanodPatrol
extends CharacterBody2D

## First patrol prototype: collision-aware waypoints, sight pursuit, and contact capture.
signal player_caught()
enum State { OFF_DUTY, PATROL, CHASE }
## Local patrol points can be edited without changing the character artwork.
@export var route := PackedVector2Array([Vector2(650, 400), Vector2(900, 400), Vector2(900, 650), Vector2(650, 650)])
## Slower than the player's sprint, allowing a visible escape opportunity.
@export var walk_speed := 65.0
@export var chase_speed := 150.0
@export var catch_radius := 22.0
var target: Node2D
var state := State.OFF_DUTY
var waypoint := 0
var _lost_time := 0.0
var _stuck_time := 0.0
var _last_position := Vector2.ZERO
var _facing := Direction8.FacingDirection.SOUTH
var _animator := PlayerAnimator.new()
@onready var vision: SeekerVisionCone = $SeekerVisionCone
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	collision_layer = 0
	_animator.setup(sprite)
	# Scan only our player target, never the Taguan hider group.
	vision.set_physics_process(false)
	set_on_duty(false)
	_sync_flashlight_origin()


## Reset on transitions only, so repeated clock updates do not restart pursuit.
func set_on_duty(enabled: bool) -> void:
	if enabled == (state != State.OFF_DUTY):
		visible = enabled
		return
	state = State.PATROL if enabled else State.OFF_DUTY
	# Queue every transition so rapid off/on calls retain the final requested layer.
	# An invisible off-duty body must not trigger canopy or house fading.
	set_deferred("collision_layer", 2 if enabled else 0)
	visible = enabled
	velocity = Vector2.ZERO
	_lost_time = 0.0
	_stuck_time = 0.0
	if enabled and not route.is_empty():
		waypoint = 0
		position = route[0]
		_last_position = global_position


func _physics_process(delta: float) -> void:
	if state == State.OFF_DUTY or not is_instance_valid(target) or route.is_empty():
		return
	var sees_player := vision.can_see_target(target)
	if sees_player:
		state = State.CHASE
		_lost_time = 0.0
	elif state == State.CHASE:
		_lost_time += delta
		if _lost_time >= 2.0:
			state = State.PATROL
	# Concealment and solid cover protect the player even at contact distance.
	if sees_player and global_position.distance_to(target.global_position) <= catch_radius:
		set_on_duty(false)
		player_caught.emit()
		return
	var goal: Vector2 = target.global_position if sees_player else get_parent().to_global(route[waypoint])
	# Once sight is lost, do not track the player's position through walls.
	if state == State.CHASE and not sees_player:
		velocity = Vector2.ZERO
		vision.facing_angle += delta * 0.5
	else:
		if state == State.PATROL and global_position.distance_to(goal) < 10.0:
			waypoint = (waypoint + 1) % route.size()
			goal = get_parent().to_global(route[waypoint])
		var direction := global_position.direction_to(goal)
		velocity = direction * (chase_speed if state == State.CHASE else walk_speed)
		_facing = Direction8.from_vector(direction)
		vision.align_to_vector(direction)
	move_and_slide()
	# Skip obstructed patrol legs rather than pushing against a prop forever.
	_stuck_time = _stuck_time + delta if global_position.distance_to(_last_position) < 0.1 else 0.0
	_last_position = global_position
	if state == State.PATROL and _stuck_time > 2.0:
		waypoint = (waypoint + 1) % route.size()
		_stuck_time = 0.0
	_animator.update_animation(_facing, velocity.length() > 1, state == State.CHASE, walk_speed, chase_speed)

	_sync_flashlight_origin()


func _sync_flashlight_origin() -> void:
	var pose := String(sprite.animation).split("_")[0]
	var grip := {"south": Vector2(-13, -47), "north": Vector2(19, -47), "east": Vector2(23, -46), "west": Vector2(-23, -46)}
	if vision.flashlight != null: vision.flashlight.position = grip.get(pose, Vector2(0, -47))

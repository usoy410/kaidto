class_name FootstepCue
extends Node2D

## World-space Footstep Sound Cue marker for Project Kaidto.
##
## Spawns dynamic footstep sound markers when characters move during Tagu-taguan.
##
## Rules:
## 1. Does NOT render ground footprint decals following the character (Call of Duty sound cue model).
## 2. ONLY active and registered when Tagu-taguan is active.
## 3. Playmate Seeker AI detects footstep sound markers to investigate running hiders fairly.

const FootstepTexture: Texture2D = preload("res://assets/sprites/effects/footstep.png")

@export var lifetime: float = 1.2
@export var source_character: Node2D = null
@export var show_ground_footprints: bool = false

var hearing_radius := 120.0

var _time_alive: float = 0.0
var _sprite: Sprite2D = null


func _init() -> void:
	add_to_group("footstep_cues")


func _ready() -> void:
	if not is_in_group("footstep_cues"):
		add_to_group("footstep_cues")
	z_index = 0
	_setup_sprite()
	_update_player_visibility()


func _setup_sprite() -> void:
	if not show_ground_footprints:
		return
	_sprite = Sprite2D.new()
	_sprite.texture = FootstepTexture
	_sprite.scale = Vector2(0.075, 0.075)
	_sprite.modulate = Color(1.0, 0.25, 0.25, 0.85)
	add_child(_sprite)


func setup(source: Node2D, facing_dir: Vector2) -> void:
	source_character = source
	if facing_dir != Vector2.ZERO:
		rotation = facing_dir.angle() + (PI * 0.5)
	_update_player_visibility()


func _process(delta: float) -> void:
	_time_alive += delta
	if _time_alive >= lifetime:
		queue_free()
		return

	if _sprite != null:
		var fade: float = 1.0 - (_time_alive / lifetime)
		_sprite.modulate.a = fade * 0.85

	_update_player_visibility()


## Checks whether this footstep cue is in the player's direct line of sight.
func _update_player_visibility() -> void:
	var player: Node2D = null
	if is_inside_tree() and get_tree() != null:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			player = players[0] as Node2D

	if player == null:
		var p: Node = get_parent()
		while p != null:
			for child in p.get_children():
				if child.is_in_group("player") and child is Node2D:
					player = child as Node2D
					break
			if player != null:
				break
			p = p.get_parent()

	if player == null:
		visible = true
		return

	# If the footstep was created by the player themselves, mark invisible
	if source_character == player:
		visible = false
		return

	# Only visible/audible as out-of-sight cue if player cannot directly see target
	if source_character != null and is_instance_valid(source_character):
		var can_player_see_source: bool = FootstepSpawner.can_player_see_target(player, source_character)
		visible = not can_player_see_source
	else:
		visible = true


func _can_player_see_target(player: Node2D, target: Node2D) -> bool:
	return FootstepSpawner.can_player_see_target(player, target)

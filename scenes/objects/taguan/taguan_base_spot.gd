class_name TaguanBaseSpot
extends Area2D

## Interactive Base Tree Spot for Taguan (Hide & Seek) in Project Kaidto.
##
## Allows players to dynamically choose their "Mother Tree" (Base) by walking
## up to an eligible tree in the barrio and pressing [E] or the HUD Interact button.
## During active gameplay, acts as the sanctuary base where hiders tag to "Save!".

## Emitted when this tree is designated as the active base for Taguan.
signal base_selected(base_spot: TaguanBaseSpot)

## Emitted when a player or NPC successfully reaches and touches the base tree.
signal base_tagged(actor: Node2D)

@export_group("Base Configuration")
## Human-readable landmark name (e.g. "Puno ng Mangga", "Acacia sa Kubo").
@export var tree_name: String = "Puno ng Mangga"

## Whether this tree is currently selected as the active Taguan base.
@export var is_active_base: bool = false:
	set(value):
		is_active_base = value
		_update_visuals()
		queue_redraw()

## Interaction prompt text displayed when approaching an unselected tree.
@export var prompt_unselected: String = "[E] Gawing Base"

## Status prompt text displayed when approaching the currently active base outside matches.
@export var prompt_active_idle: String = "★ Base ng Taguan"

## Emergency sprint prompt text displayed during active Taguan rounds.
@export var prompt_save: String = "[E] Save!"

@export_group("Chalk Marker Styling")
## Color of the traditional ground chalk / charcoal boundary ring.
@export var chalk_color: Color = Color(0.96, 0.94, 0.82, 0.75)

## Radius of the chalk boundary ring in pixels.
@export var chalk_radius: float = 42.0

## Whether an active Taguan minigame match is in progress.
var is_game_active: bool = false:
	set(value):
		is_game_active = value
		_update_prompt_text()

## Cached reference to the Player if currently within interaction range.
var _player_inside: Node2D = null

## Active tween for prompt badge fade and tactile pop.
var _badge_tween: Tween

## Reference to the floating interaction prompt Label.
@onready var prompt_badge: Label = $PromptBadge

## Reference to the CollisionShape2D node.
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


## Ensures child node references are initialized even if accessed early.
func _ensure_node_references() -> void:
	if prompt_badge == null:
		prompt_badge = get_node_or_null("PromptBadge")
	if collision_shape == null:
		collision_shape = get_node_or_null("CollisionShape2D")


func _ready() -> void:
	add_to_group("taguan_base_spots")
	_ensure_node_references()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	# Ensure the chalk ring renders beneath entities on the grass
	z_index = 0
	_update_visuals()

	# Start prompt badge hidden
	if prompt_badge != null:
		prompt_badge.modulate.a = 0.0
		prompt_badge.scale = Vector2(0.85, 0.85)


func _draw() -> void:
	# Render the authentic barrio chalk ring on the ground when designated as base
	if is_active_base:
		draw_arc(Vector2.ZERO, chalk_radius, 0.0, TAU, 36, chalk_color, 2.5, true)
		# Subtle inner accent line
		var inner_color := Color(chalk_color.r, chalk_color.g, chalk_color.b, chalk_color.a * 0.4)
		draw_arc(Vector2.ZERO, chalk_radius - 4.0, 0.0, TAU, 36, inner_color, 1.0, true)


## Handles body entering the tree base perimeter.
func _on_body_entered(body: Node2D) -> void:
	if body.has_signal("interacted"):
		_player_inside = body
		if not body.interacted.is_connected(_on_player_interacted):
			body.interacted.connect(_on_player_interacted)
		_show_prompt(true)


## Handles body leaving the tree base perimeter.
func _on_body_exited(body: Node2D) -> void:
	if body == _player_inside:
		if body.interacted.is_connected(_on_player_interacted):
			body.interacted.disconnect(_on_player_interacted)
		_player_inside = null
		_show_prompt(false)


## Triggered via Player.interacted signal or direct script invocation.
func _on_player_interacted() -> void:
	if _player_inside != null:
		interact(_player_inside)


## Primary interaction hook called via [E], Gamepad, or HUD Interact button.
func interact(actor: Node2D) -> void:
	if not is_active_base:
		# Designate this tree as the active base
		set_as_active_base()
		base_selected.emit(self)
	else:
		# Already the active base: trigger Taguan "Save!" / Base Tag
		base_tagged.emit(actor)

	_play_tactile_bounce()


## Designates this spot as the active base, automatically deselecting other trees.
func set_as_active_base() -> void:
	is_active_base = true
	if is_inside_tree():
		get_tree().call_group("taguan_base_spots", "deactivate_if_other", self)
	elif get_parent() != null:
		for sibling in get_parent().get_children():
			if sibling is TaguanBaseSpot and sibling != self:
				sibling.deactivate_if_other(self)
	_update_prompt_text()
	queue_redraw()


## Called across the "taguan_base_spots" group to ensure only one base is active.
func deactivate_if_other(selected_spot: TaguanBaseSpot) -> void:
	if self != selected_spot and is_active_base:
		is_active_base = false
		_update_prompt_text()
		queue_redraw()


## Updates the prompt badge text based on active status and game state.
func _update_prompt_text() -> void:
	_ensure_node_references()
	if prompt_badge == null:
		return

	if not is_active_base:
		prompt_badge.text = prompt_unselected
	elif is_game_active:
		prompt_badge.text = prompt_save
	else:
		prompt_badge.text = prompt_active_idle


## Updates visual elements (chalk ring and text).
func _update_visuals() -> void:
	_update_prompt_text()
	queue_redraw()


## Smoothly animates the floating prompt badge in or out.
func _show_prompt(visible_state: bool) -> void:
	_ensure_node_references()
	if prompt_badge == null:
		return

	if _badge_tween and _badge_tween.is_valid():
		_badge_tween.kill()

	_badge_tween = create_tween().set_parallel(true)
	var target_alpha := 1.0 if visible_state else 0.0
	var target_scale := Vector2.ONE if visible_state else Vector2(0.85, 0.85)

	_badge_tween.tween_property(prompt_badge, "modulate:a", target_alpha, 0.2)
	_badge_tween.tween_property(prompt_badge, "scale", target_scale, 0.2)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)


## Plays a punchy tactile pop animation when interacted.
func _play_tactile_bounce() -> void:
	if prompt_badge == null:
		return

	var bounce_tween := create_tween()
	bounce_tween.tween_property(prompt_badge, "scale", Vector2(1.2, 1.2), 0.08)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)
	bounce_tween.tween_property(prompt_badge, "scale", Vector2.ONE, 0.12)\
		.set_trans(Tween.TRANS_ELASTIC)\
		.set_ease(Tween.EASE_OUT)

class_name PropOcclusionArea2D
extends Area2D

## Reusable 2D occlusion trigger component for tall barrio props (trees, houses).
## Detects when the player or tracked characters walk behind the prop's upper occluding zone
## (canopy, roof, walls), smoothly modulating the occluding sprite's transparency to ~0.45
## so the character remains fully visible, and smoothly restoring full opacity (1.0) when all
## characters exit the zone.

## Emitted when the overall occlusion state transitions between occluded and unoccluded.
signal occlusion_changed(is_occluded: bool)

## Emitted when a character enters the upper occluding zone.
signal character_entered(character: Node2D)

## Emitted when a character exits the upper occluding zone.
signal character_exited(character: Node2D)

@export_group("Occlusion Settings")
## Target alpha applied to the prop sprite when a character is occluded behind it (~0.45).
@export_range(0.0, 1.0) var occluded_alpha: float = 0.45

## Standard alpha restored when all characters exit the occluding zone (1.0).
@export_range(0.0, 1.0) var default_alpha: float = 1.0

## Duration in seconds for the smooth fade transition (<= 0.2s duration).
@export var fade_duration: float = 0.15

@export_group("References")
## Optional direct reference to the CanvasItem (Sprite2D) to fade.
## If null, automatically resolves to the parent prop's Sprite2D.
@export var target_sprite: CanvasItem

## Active tween handling transparency transitions.
var _fade_tween: Tween

## Tracked character bodies currently inside the occlusion zone.
var _occluded_characters: Array[Node2D] = []

## Whether the prop is currently occluded by at least one character.
var is_occluded: bool = false


func _init() -> void:
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false


func _ready() -> void:
	# Detection area: collision_layer 0 (does not block physics), collision_mask 3 (detects CharacterBody2D layer 1 & 2)
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false
	add_to_group("prop_occlusion_areas")

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)

	if target_sprite == null:
		target_sprite = _resolve_target_sprite()


## Handles bodies entering the upper occluding zone.
func _on_body_entered(body: Node2D) -> void:
	if not is_character(body):
		return

	_clean_invalid_characters()
	if not _occluded_characters.has(body):
		_occluded_characters.append(body)
		character_entered.emit(body)
		if not body.tree_exited.is_connected(_on_character_tree_exited.bind(body)):
			body.tree_exited.connect(_on_character_tree_exited.bind(body), CONNECT_ONE_SHOT)

	_update_occlusion_state()


## Handles bodies exiting the upper occluding zone.
func _on_body_exited(body: Node2D) -> void:
	if not is_character(body):
		return

	if is_instance_valid(body) and body.tree_exited.is_connected(_on_character_tree_exited.bind(body)):
		body.tree_exited.disconnect(_on_character_tree_exited.bind(body))

	_occluded_characters.erase(body)
	_clean_invalid_characters()
	character_exited.emit(body)
	_update_occlusion_state()


## Cleans up tracking when an occluded character exits the scene tree unexpectedly.
func _on_character_tree_exited(body: Node2D) -> void:
	_occluded_characters.erase(body)
	_clean_invalid_characters()
	_update_occlusion_state()


## Purges any freed, null, or out-of-tree character references.
func _clean_invalid_characters() -> void:
	var valid: Array[Node2D] = []
	for c in _occluded_characters:
		if is_instance_valid(c) and c.is_inside_tree():
			valid.append(c)
	_occluded_characters = valid


## A body can cross the sorting origin without leaving the canopy trigger.
func _physics_process(_delta: float) -> void:
	if not _occluded_characters.is_empty():
		_clean_invalid_characters()
		_update_occlusion_state()


## Re-evaluates occlusion status and triggers smooth opacity tweening when state changes.
func _update_occlusion_state() -> void:
	var prop := get_parent() as Node2D
	var should_be_occluded := _occluded_characters.any(func(character):
		return prop == null or character.global_position.y < prop.global_position.y)
	if should_be_occluded != is_occluded:
		is_occluded = should_be_occluded
		occlusion_changed.emit(is_occluded)
		_animate_opacity(occluded_alpha if is_occluded else default_alpha)


## Smoothly interpolates target sprite alpha channel using a Tween.
func _animate_opacity(target_alpha: float) -> void:
	var sprite_node := _resolve_target_sprite()
	if sprite_node == null:
		return

	if not is_inside_tree():
		sprite_node.modulate.a = target_alpha
		return

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	_fade_tween = create_tween()
	if _fade_tween != null:
		_fade_tween.tween_property(sprite_node, "modulate:a", target_alpha, fade_duration)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_OUT)


## Identifies whether an overlapping body is a tracked character (Player, Playmate, CharacterBody2D).
func is_character(body: Node) -> bool:
	if not is_instance_valid(body):
		return false
	if body is CharacterBody2D:
		return true
	if body.is_in_group("characters") or body.is_in_group("players") or body.is_in_group("playmates") or body.is_in_group("hiders"):
		return true
	return false


## Resolves the target CanvasItem to fade by querying target_sprite, parent's sprite property, or child nodes.
func _resolve_target_sprite() -> CanvasItem:
	if target_sprite != null and is_instance_valid(target_sprite):
		return target_sprite

	var parent := get_parent()
	if parent != null:
		if "sprite" in parent and parent.sprite is CanvasItem:
			return parent.sprite
		if parent.has_node("Sprite2D"):
			return parent.get_node("Sprite2D") as CanvasItem
		if parent is CanvasItem:
			return parent as CanvasItem

	if has_node("Sprite2D"):
		return get_node("Sprite2D") as CanvasItem

	return null


## Returns the currently active Tween handling fade transitions, if any.
func get_fade_tween() -> Tween:
	return _fade_tween


## Returns the list of currently occluded characters.
func get_occluded_characters() -> Array[Node2D]:
	_clean_invalid_characters()
	return _occluded_characters.duplicate()


## Returns the current alpha value of the target sprite.
func get_current_alpha() -> float:
	var s := _resolve_target_sprite()
	return s.modulate.a if s != null else 1.0

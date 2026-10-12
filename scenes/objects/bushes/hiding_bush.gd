class_name HidingBush
extends Area2D

## Interactive Bush entity supporting stealth and hiding mechanics for traditional games (e.g. Taguan).
## Detects when the player enters or leaves the bush, dynamically adjusting transparency
## for visual feedback and emitting stealth signals for tagger / seeker AI detection.

## Emitted when a player enters or exits the bush concealment zone.
signal player_hidden(is_hidden: bool)

@export_group("Stealth Settings")
## Target opacity applied to the bush sprite when a player is concealed inside.
@export_range(0.1, 1.0) var concealed_opacity: float = 0.65

## Duration in seconds for the fade transition when entering/exiting concealment.
@export var fade_duration: float = 0.2

@export_group("References")
## Reference to the Sprite2D displaying the bush texture.
@onready var sprite: Sprite2D = $Sprite2D

## Reference to the LightOccluder2D node casting dynamic flashlight shadows behind the bush.
@onready var light_occluder: LightOccluder2D = $LightOccluder2D

## Active tween handling transparency transitions.
var _fade_tween: Tween


func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	add_to_group("bushes")
	add_to_group("props")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


## Handles entering bodies, activating concealment if the body is a Player or Playmate.
func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.is_hidden = true
		_animate_opacity(concealed_opacity)
		player_hidden.emit(true)
	elif body.has_method("set_concealed"):
		body.set_concealed(true)
		_animate_opacity(concealed_opacity)


## Handles exiting bodies, restoring standard opacity if the body is a Player or Playmate.
func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		body.is_hidden = false
		_animate_opacity(1.0)
		player_hidden.emit(false)
	elif body.has_method("set_concealed"):
		body.set_concealed(false)
		_animate_opacity(1.0)


## Smoothly interpolates the bush sprite alpha channel to provide tactile visual feedback.
func _animate_opacity(target_alpha: float) -> void:
	if sprite == null:
		return

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	_fade_tween = create_tween()
	_fade_tween.tween_property(sprite, "modulate:a", target_alpha, fade_duration)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_OUT)

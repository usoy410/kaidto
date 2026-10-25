extends Node

## Ctrl and the touch button share this toggle without changing the player's root API.
@onready var player: Player = get_parent()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("crouch") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	player.movement_ctrl.is_crouching = not player.movement_ctrl.is_crouching

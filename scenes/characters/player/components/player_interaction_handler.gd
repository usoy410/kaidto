class_name PlayerInteractionHandler
extends RefCounted

## Manages player action input dispatching, proximity interactions, and skill activations.
##
## Decouples event consumption and action routing from kinematic physics processing (<150 lines).

## Emitted when the player activates the interaction action or button.
signal interacted()

## Emitted when an action or skill is triggered (e.g., whistle, peek, crouch).
signal action_triggered(action_name: String)

## Callables wired by the parent Player coordinator to handle auxiliary toggles.
var on_toggle_flashlight: Callable
var on_toggle_running: Callable


## Processes unhandled input events for player actions and consumes handled events.
func handle_input(event: InputEvent, viewport: Viewport = null) -> bool:
	if event.is_action_pressed("toggle_flashlight"):
		if on_toggle_flashlight.is_valid():
			on_toggle_flashlight.call()
		_consume_input(viewport)
		return true

	if event.is_action_pressed("sprint"):
		if on_toggle_running.is_valid():
			on_toggle_running.call()
		_consume_input(viewport)
		return true

	if event.is_action_pressed("interact"):
		interact()
		_consume_input(viewport)
		return true

	return false


## Triggers an interaction and emits the interacted signal.
func interact() -> void:
	interacted.emit()


## Triggers an arbitrary skill or action by identifier.
func trigger_skill(skill_name: String) -> void:
	action_triggered.emit(skill_name)


func _consume_input(viewport: Viewport) -> void:
	if viewport != null:
		viewport.set_input_as_handled()

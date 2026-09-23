class_name JoystickInputBridge
extends RefCounted

## Helper bridging virtual joystick vector output to Player state and Godot InputMap.
## Dispatches synthetic move actions and synchronizes touch vectors cleanly.

var player: Player
var simulate_input_actions: bool = true
var _simulated_actions := {"move_up": false, "move_down": false, "move_left": false, "move_right": false}

func _init(target_player: Player = null, should_simulate: bool = true) -> void:
	player = target_player
	simulate_input_actions = should_simulate


## Synchronizes movement vector to Player and dispatches synthetic InputMap actions.
func dispatch(vector: Vector2) -> void:
	if player != null and "touch_movement_vector" in player:
		player.touch_movement_vector = vector
	if simulate_input_actions:
		_set_action("move_up", vector.y < -0.2)
		_set_action("move_down", vector.y > 0.2)
		_set_action("move_left", vector.x < -0.2)
		_set_action("move_right", vector.x > 0.2)


## Releases all active simulated input actions and clears player touch movement.
func release_all() -> void:
	dispatch(Vector2.ZERO)
	for action in _simulated_actions.keys():
		_set_action(action, false)


func _set_action(action: String, pressed: bool) -> void:
	if _simulated_actions[action] != pressed:
		_simulated_actions[action] = pressed
		if InputMap.has_action(action):
			if pressed: Input.action_press(action)
			else: Input.action_release(action)


## Discovers the active Player node in the given tree or ancestor hierarchy.
static func find_player(node: Node) -> Player:
	if node == null:
		return null
	if node.is_inside_tree() and node.get_tree() != null:
		var found = node.get_tree().get_first_node_in_group("player")
		if found is Player:
			return found as Player
		if node.get_tree().current_scene != null:
			var sc_found = node.get_tree().current_scene.find_child("Player", true, false)
			if sc_found is Player:
				return sc_found as Player
	var curr: Node = node.get_parent()
	while curr != null:
		if curr.has_node("Player"):
			var p = curr.get_node("Player")
			if p is Player:
				return p as Player
		curr = curr.get_parent()
	return null



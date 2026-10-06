class_name PlaymateWanderController
extends Node2D

## Autonomous ambient wandering, personal space avoidance, and peer invitation AI.
## Keeps barrio playmates feeling alive when outside matches:
## 1. Casual ambient strolls around their home area instead of static standing.
## 2. Respects player personal space (never clusters or blocks player movement).
## 3. Can run over to invite nearby uninvited playmates when excited.
## 4. Gathers around the designated Base Tree when invited without crowding.

@onready var playmate: CharacterBody2D = get_parent() as CharacterBody2D

var home_position: Vector2 = Vector2.ZERO
@export var wander_radius: float = 75.0
@export var min_player_distance: float = 70.0

var _wander_timer: float = 2.0
var _is_inviting_peer: bool = false
var _peer_target: Node2D = null

func _ready() -> void:
	_ensure_playmate()
	_wander_timer = randf_range(1.5, 4.0)

func _physics_process(delta: float) -> void:
	if _ensure_playmate() == null or playmate.get("taguan_state") != 0:
		return
	if _is_inviting_peer:
		_process_peer_invitation()
		return
	_prevent_player_crowding()
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(3.0, 6.5)
		_execute_ambient_step()

func _ensure_playmate() -> CharacterBody2D:
	if playmate == null:
		playmate = get_parent() as CharacterBody2D
		if playmate != null and home_position == Vector2.ZERO:
			home_position = _get_pos(playmate)
	return playmate

## Checks and enforces personal space from the player.
func _prevent_player_crowding() -> void:
	if _ensure_playmate() == null:
		return
	var player := _find_player()
	if player == null:
		return
	var my_pos := _get_pos(playmate)
	var player_pos := _get_pos(player)
	var to_player := player_pos - my_pos
	var dist := to_player.length()
	if dist < min_player_distance and dist > 1.0:
		var yield_dir := -to_player.normalized()
		var step_target := my_pos + yield_dir * (min_player_distance - dist + 20.0)
		playmate.move_to(step_target, false)

func _execute_ambient_step() -> void:
	var base := _find_active_base()
	var is_invited: bool = playmate.get("is_invited") if playmate != null else false
	if is_invited and base != null:
		var angle := randf() * TAU
		var dist := randf_range(40.0, 75.0)
		playmate.move_to(_get_pos(base) + Vector2(cos(angle), sin(angle)) * dist, false)
	elif randf() < 0.65:
		var angle := randf() * TAU
		var dist := randf_range(25.0, wander_radius)
		playmate.move_to(home_position + Vector2(cos(angle), sin(angle)) * dist, false)

func try_invite_peer() -> bool:
	if _ensure_playmate() == null:
		return false
	var uninvited := _find_uninvited_friends()
	if uninvited.is_empty():
		return false

	var my_pos := _get_pos(playmate)
	uninvited.sort_custom(func(a: Node2D, b: Node2D) -> bool: return my_pos.distance_squared_to(_get_pos(a)) < my_pos.distance_squared_to(_get_pos(b)))
	_peer_target = uninvited[0]
	_is_inviting_peer = true
	var friend_name: String = _peer_target.get("playmate_name") if _peer_target.get("playmate_name") != null else _peer_target.name
	_shout_dialogue("Yayain ko si %s!" % [friend_name])
	playmate.move_to(_get_pos(_peer_target) + Vector2(28.0, 0.0), true)
	return true

func _process_peer_invitation() -> void:
	if _peer_target == null or _peer_target.get("is_invited"):
		_is_inviting_peer = false
		return
	if _get_pos(playmate).distance_to(_get_pos(_peer_target)) <= 55.0:
		var interactor: Area2D = _peer_target.get_node_or_null("PlaymateInteractor")
		if interactor != null and interactor.has_method("interact"):
			interactor.interact(playmate)
		_is_inviting_peer = false
		_wander_timer = 2.0

func _shout_dialogue(text: String) -> void:
	var interactor: Area2D = playmate.get_node_or_null("PlaymateInteractor")
	if interactor != null and interactor.has_method("show_dialogue"):
		interactor.show_dialogue(text, 2.5)

func _get_pos(node: Node2D) -> Vector2:
	if node == null: return Vector2.ZERO
	return node.global_position if (node.global_position != Vector2.ZERO or node.position == Vector2.ZERO) else node.position

func _find_uninvited_friends() -> Array[Node2D]:
	var list: Array[Node2D] = []
	if is_inside_tree() and get_tree() != null:
		for n in get_tree().get_nodes_in_group("playmates"):
			if n != playmate and n is Node2D and not n.get("is_invited"):
				list.append(n)
	var curr: Node = get_parent()
	while curr != null:
		for child in curr.get_children():
			var is_player: bool = child.is_in_group("player") or child.name == "Player"
			var is_pm: bool = child.is_in_group("playmates") or child.has_node("PlaymateInteractor") or child.get("archetype") != null
			if child != playmate and not is_player and is_pm and not child.get("is_invited"):
				if not list.has(child): list.append(child)
		curr = curr.get_parent()
	return list

func _find_active_base() -> Area2D:
	if is_inside_tree() and get_tree() != null:
		for spot in get_tree().get_nodes_in_group("taguan_base_spots"):
			if spot.get("is_active_base"): return spot
	var curr: Node = get_parent()
	while curr != null:
		for child in curr.get_children():
			if child.get("is_active_base"): return child as Area2D
		curr = curr.get_parent()
	return null

func _find_player() -> Node2D:
	var p = NodeUtils.find_player(self)
	if p != null: return p
	var curr: Node = get_parent()
	while curr != null:
		for child in curr.get_children():
			if child != playmate and (child.is_in_group("player") or child.name == "Player"):
				return child as Node2D
		curr = curr.get_parent()
	return null

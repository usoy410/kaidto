class_name PlaymateWanderController
extends Node2D

## Autonomous ambient wandering, player pause, companion travel, and peer recruitment AI.
## Behavior rules:
## 1. When uninvited: Normal barrio NPC wandering near home. Pauses walking if bumping or near player.
## 2. When invited: Travels with the player in inviting more, with autonomous peer recruitment and pauses near player.
## 3. Strictly <150 lines compliant.

@onready var playmate: CharacterBody2D = get_parent() as CharacterBody2D

var home_position: Vector2 = Vector2.ZERO
@export var wander_radius: float = 75.0
@export var near_player_pause_distance: float = 45.0
@export var follow_trigger_distance: float = 80.0
@export var follow_stop_distance: float = 50.0

var _wander_timer: float = 2.0
var _peer_check_timer: float = 3.0
var _is_inviting_peer: bool = false
var _peer_target: Node2D = null
var is_paused_near_player: bool = false

func _ready() -> void:
	_ensure_playmate()
	_wander_timer = randf_range(1.5, 3.5)

func _physics_process(delta: float) -> void:
	if _ensure_playmate() == null or playmate.get("taguan_state") != 0: return
	if _is_inviting_peer:
		_process_peer_invitation()
		return
	var is_invited: bool = playmate.get("is_invited") if playmate != null else false
	if is_invited: _process_invited_behavior(delta)
	else: _process_uninvited_behavior(delta)

func _ensure_playmate() -> CharacterBody2D:
	if playmate == null:
		playmate = get_parent() as CharacterBody2D
		if playmate != null and home_position == Vector2.ZERO:
			home_position = _get_pos(playmate)
	return playmate

func _process_uninvited_behavior(delta: float) -> void:
	if _ensure_playmate() == null: return
	var player := _find_player()
	if player != null:
		var to_player := _get_pos(player) - _get_pos(playmate)
		var dist := to_player.length()
		if dist <= near_player_pause_distance or _check_player_bump(player):
			is_paused_near_player = true
			if playmate.has_target: playmate.stop_movement()
			if to_player.length_squared() > 1.0: playmate.facing_direction = Direction8.from_vector(to_player)
			return
		elif dist > near_player_pause_distance + 15.0:
			is_paused_near_player = false
	if is_paused_near_player: return
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(3.0, 6.0)
		var angle := randf() * TAU
		playmate.move_to(home_position + Vector2(cos(angle), sin(angle)) * randf_range(25.0, wander_radius), false)

func _process_invited_behavior(delta: float) -> void:
	if _ensure_playmate() == null: return
	_peer_check_timer -= delta
	if _peer_check_timer <= 0.0:
		_peer_check_timer = randf_range(3.5, 6.5)
		if randf() < 0.5 and try_invite_peer(): return
	var player := _find_player()
	if player == null: return
	var to_player := _get_pos(player) - _get_pos(playmate)
	var dist := to_player.length()
	if dist <= follow_stop_distance or _check_player_bump(player):
		is_paused_near_player = true
		if playmate.has_target: playmate.stop_movement()
		if to_player.length_squared() > 1.0: playmate.facing_direction = Direction8.from_vector(to_player)
		return
	is_paused_near_player = false
	if dist > follow_trigger_distance:
		playmate.move_to(_get_pos(player) - to_player.normalized() * (follow_stop_distance + 12.0), dist > 140.0)
	elif not playmate.has_target:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = randf_range(2.5, 4.5)
			var angle := randf() * TAU
			playmate.move_to(_get_pos(player) + Vector2(cos(angle), sin(angle)) * randf_range(follow_stop_distance, follow_trigger_distance - 5.0), false)

func _check_player_bump(player: Node2D) -> bool:
	if playmate == null: return false
	for i in range(playmate.get_slide_collision_count()):
		var col := playmate.get_slide_collision(i)
		if col != null and col.get_collider() == player: return true
	return false

func try_invite_peer() -> bool:
	if _ensure_playmate() == null: return false
	var uninvited := _find_uninvited_friends()
	if uninvited.is_empty(): return false
	var my_pos := _get_pos(playmate)
	uninvited.sort_custom(func(a: Node2D, b: Node2D) -> bool: return my_pos.distance_squared_to(_get_pos(a)) < my_pos.distance_squared_to(_get_pos(b)))
	_peer_target = uninvited[0]
	_is_inviting_peer = true
	var fname: String = _peer_target.get("playmate_name") if _peer_target.get("playmate_name") != null else _peer_target.name
	_shout_dialogue("Yayain ko si %s!" % [fname])
	playmate.move_to(_get_pos(_peer_target) + Vector2(28.0, 0.0), true)
	return true

func _process_peer_invitation() -> void:
	if _peer_target == null or _peer_target.get("is_invited"):
		_is_inviting_peer = false
		return
	if _get_pos(playmate).distance_to(_get_pos(_peer_target)) <= 55.0:
		var interactor: Area2D = _peer_target.get_node_or_null("PlaymateInteractor")
		if interactor != null and interactor.has_method("interact"): interactor.interact(playmate)
		_is_inviting_peer = false
		_wander_timer = 2.0

func _shout_dialogue(text: String) -> void:
	var interactor: Area2D = playmate.get_node_or_null("PlaymateInteractor")
	if interactor != null and interactor.has_method("show_dialogue"): interactor.show_dialogue(text, 2.5)

func _get_pos(node: Node2D) -> Vector2:
	if node == null: return Vector2.ZERO
	return node.global_position if (node.global_position != Vector2.ZERO or node.position == Vector2.ZERO) else node.position

func _find_uninvited_friends() -> Array[Node2D]:
	var list: Array[Node2D] = []
	if is_inside_tree() and get_tree() != null:
		for n in get_tree().get_nodes_in_group("playmates"):
			if n != playmate and n is Node2D and not n.get("is_invited"): list.append(n)
	var curr: Node = get_parent()
	while curr != null:
		for child in curr.get_children():
			var is_pm: bool = child != playmate and not child.is_in_group("player") and child.name != "Player" and child.has_node("PlaymateInteractor") and not child.get("is_invited")
			if is_pm and not list.has(child): list.append(child as Node2D)
		curr = curr.get_parent()
	return list

func _find_player() -> Node2D:
	var p = NodeUtils.find_player(self)
	if p != null: return p
	var curr: Node = get_parent()
	while curr != null:
		var candidate: Node = curr.get_node_or_null("Player")
		if candidate is Node2D: return candidate as Node2D
		curr = curr.get_parent()
	return null

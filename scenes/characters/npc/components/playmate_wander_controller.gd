class_name PlaymateWanderController
extends Node2D

## Autonomous companion travel, base gathering, anti-clustering, and authentic child AI.

const PlaymateKidBehavior = preload("res://scenes/characters/npc/components/playmate_kid_behavior.gd")
const PlaymateObstacleAvoider = preload("res://scenes/characters/npc/components/playmate_obstacle_avoider.gd")

@onready var playmate: CharacterBody2D = get_parent() as CharacterBody2D

## Designated home coordinates of the playmate (defaults to front door of assigned house).
var home_position: Vector2 = Vector2.ZERO

## Whether the playmate is currently walking toward their assigned home house.
var is_visiting_home: bool = false

var _assigned_house: Node2D = null

## Internal flag tracking whether home house resolution has completed (one-shot / deferred).
var _house_resolved: bool = false

## Assigned home house entity for the playmate. Resolves once (at ready, on access, or first tick).
var assigned_house: Node2D:
	get:
		if not _house_resolved and _assigned_house == null:
			_assign_home_house()
			if _assigned_house != null:
				_house_resolved = true
		return _assigned_house
	set(val):
		_assigned_house = val
		_house_resolved = true

@export var wander_radius: float = 140.0
@export var near_player_pause_distance: float = 45.0
@export var follow_trigger_distance: float = 80.0
@export var follow_stop_distance: float = 50.0
@export var min_walk_duration: float = 12.0
@export var max_walk_duration: float = 55.0

var _wander_timer: float = 2.0
var _peer_check_timer: float = 3.0
var _fidget_timer: float = 2.0
var _banter_timer: float = 12.0
var _is_inviting_peer: bool = false
var _is_inspecting_prop: bool = false
var _peer_target: Node2D = null
var is_paused_near_player: bool = false


func _ready() -> void:
	_ensure_playmate()
	_wander_timer = randf_range(1.0, 3.0)
	if playmate != null and playmate.has_signal("stuck_abandoned") and not playmate.stuck_abandoned.is_connected(_on_playmate_stuck):
		playmate.stuck_abandoned.connect(_on_playmate_stuck)
	_assign_home_house()
	if _assigned_house != null:
		_house_resolved = true


## Returns the front door coordinates of a house entity, or its position as fallback.
func _door_of(house: Node2D) -> Vector2:
	if house == null:
		return Vector2.ZERO
	if house.has_method("get_front_door_position"):
		return house.get_front_door_position()
	return _get_pos(house)


## Locates and binds designated resident home house and front door threshold coordinates.
func _assign_home_house() -> void:
	if playmate == null:
		playmate = get_parent() as CharacterBody2D
	if playmate == null:
		return
	var pname: String = str(playmate.get("playmate_name")) if playmate.get("playmate_name") != null else ""
	var house: Node2D = PlaymateKidBehavior.find_assigned_house(self, pname)
	if house != null:
		_assigned_house = house
		home_position = _door_of(_assigned_house)


func _on_playmate_stuck() -> void:
	if playmate == null:
		return
	_wander_timer = 0.5
	_pick_next_exploration_leg()


func _physics_process(delta: float) -> void:
	if _ensure_playmate() == null or playmate.get("taguan_state") != 0:
		return
	if not _house_resolved:
		_house_resolved = true
		if _assigned_house == null:
			_assign_home_house()
	if _is_inviting_peer:
		_process_peer_invitation()
		return
	if playmate.get("is_invited"):
		_process_invited_behavior(delta)
	else:
		_process_uninvited_behavior(delta)


func _ensure_playmate() -> CharacterBody2D:
	if playmate == null:
		playmate = get_parent() as CharacterBody2D
	if playmate != null and home_position == Vector2.ZERO:
		if _assigned_house != null:
			home_position = _door_of(_assigned_house)
		else:
			home_position = _get_pos(playmate)
	return playmate


func _process_uninvited_behavior(delta: float) -> void:
	if _ensure_playmate() == null:
		return
	var player := NodeUtils.find_player(self)
	if player != null:
		var to_p := _get_pos(player) - _get_pos(playmate)
		if to_p.length() <= near_player_pause_distance or _check_player_bump(player):
			is_paused_near_player = true
			if playmate.has_target:
				playmate.stop_movement()
			if to_p.length_squared() > 1.0:
				playmate.facing_direction = Direction8.from_vector(to_p)
			return
		elif to_p.length() > near_player_pause_distance + 15.0:
			is_paused_near_player = false
	if is_paused_near_player:
		return
	_wander_timer -= delta
	if _wander_timer <= 0.0 or not playmate.has_target:
		_pick_next_exploration_leg()


func _pick_next_exploration_leg() -> void:
	if _assigned_house == null:
		_assign_home_house()
	_wander_timer = randf_range(min_walk_duration, max_walk_duration)
	var roll := randf()
	if roll < 0.35 and _assigned_house != null and is_instance_valid(_assigned_house):
		is_visiting_home = true
		var door: Vector2 = _door_of(_assigned_house)
		playmate.move_to(door + Vector2(randf_range(-16.0, 16.0), randf_range(-8.0, 8.0)), false)
	elif roll < 0.70:
		is_visiting_home = false
		_is_inspecting_prop = PlaymateKidBehavior.trigger_curiosity_wander(playmate, _get_pos(playmate), _get_peer_playmates())
	else:
		is_visiting_home = false
		var space_state := playmate.get_world_2d().direct_space_state if (playmate.is_inside_tree() and playmate.get_world_2d() != null) else null
		var center_pt := home_position if home_position != Vector2.ZERO else _get_pos(playmate)
		playmate.move_to(PlaymateObstacleAvoider.find_clear_wander_target(center_pt, 60.0, wander_radius, space_state, [playmate.get_rid()]), false)


func _process_invited_behavior(delta: float) -> void:
	if _ensure_playmate() == null:
		return
	_peer_check_timer -= delta
	if _peer_check_timer <= 0.0:
		_peer_check_timer = randf_range(4.0, 7.5)
		if randf() < 0.45 and try_invite_peer():
			return
	var base := _get_active_base()
	if base != null:
		if _get_pos(playmate).distance_to(_get_pos(base)) > 65.0:
			playmate.move_to(_get_pos(base) + PlaymateKidBehavior.get_archetype_offset(playmate, Vector2.DOWN), false)
			return
		elif not playmate.has_target:
			_process_lingering_curiosity(delta, _get_pos(base))
			return
	var player := NodeUtils.find_player(self)
	if player == null:
		return
	var to_p := _get_pos(player) - _get_pos(playmate)
	var dist := to_p.length()
	_banter_timer -= delta
	if dist <= follow_stop_distance or _check_player_bump(player):
		is_paused_near_player = true
		if playmate.has_target:
			playmate.stop_movement()
		if to_p.length_squared() > 1.0:
			playmate.facing_direction = Direction8.from_vector(to_p)
		_process_lingering_curiosity(delta, _get_pos(player))
		return
	if dist > follow_trigger_distance:
		is_paused_near_player = false
		if _is_inspecting_prop and dist > 130.0 and _banter_timer <= 0.0:
			_shout_dialogue(PlaymateKidBehavior.get_catchup_banter(playmate.get("playmate_name")))
			_banter_timer = randf_range(16.0, 26.0)
		_is_inspecting_prop = false
		playmate.move_to(_get_pos(player) + PlaymateKidBehavior.get_archetype_offset(playmate, to_p) + PlaymateKidBehavior.get_peer_separation(playmate, _get_peer_playmates()), dist > 140.0)
	elif not playmate.has_target:
		is_paused_near_player = false
		_process_lingering_curiosity(delta, _get_pos(player))


func _process_lingering_curiosity(delta: float, target_pos: Vector2) -> void:
	_fidget_timer -= delta
	if _fidget_timer <= 0.0:
		_fidget_timer = randf_range(1.8, 3.8)
		playmate.facing_direction = PlaymateKidBehavior.get_random_facing(playmate.facing_direction)
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(3.0, 5.5)
		_is_inspecting_prop = PlaymateKidBehavior.trigger_curiosity_wander(playmate, target_pos, _get_peer_playmates())
		if _banter_timer <= 0.0 and randf() < 0.35:
			var pname: String = playmate.get("playmate_name") if playmate != null else "Kalaro"
			_shout_dialogue(PlaymateKidBehavior.get_inspection_banter(pname) if _is_inspecting_prop else PlaymateKidBehavior.get_ambient_banter(pname))
			_banter_timer = randf_range(16.0, 25.0)


func _check_player_bump(player: Node2D) -> bool:
	if playmate == null or player == null:
		return false
	if (_get_pos(player) - _get_pos(playmate)).length() <= 24.0:
		return true
	for i in playmate.get_slide_collision_count():
		if playmate.get_slide_collision(i).get_collider() == player:
			return true
	return false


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
	var fname: String = _peer_target.get("playmate_name") if _peer_target.get("playmate_name") != null else _peer_target.name
	_shout_dialogue("Yayain ko si %s!" % [fname])
	playmate.move_to(_get_pos(_peer_target) + Vector2(28.0, 0.0), true)
	return true


func _process_peer_invitation() -> void:
	if _peer_target == null or _peer_target.get("is_invited"):
		_is_inviting_peer = false
		return
	if _get_pos(playmate).distance_to(_get_pos(_peer_target)) <= 55.0:
		var inter: Area2D = _peer_target.get_node_or_null("PlaymateInteractor")
		if inter != null and inter.has_method("interact"):
			inter.interact(playmate)
		_is_inviting_peer = false
		_wander_timer = 2.0


func _shout_dialogue(text: String) -> void:
	var inter: Area2D = playmate.get_node_or_null("PlaymateInteractor") if playmate != null else null
	if inter != null and inter.has_method("show_dialogue"):
		inter.show_dialogue(text, 2.5)


func _get_pos(n: Node2D) -> Vector2:
	if n != null and (n.global_position != Vector2.ZERO or n.position == Vector2.ZERO):
		return n.global_position
	return n.position if n != null else Vector2.ZERO


func _get_peer_playmates() -> Array[Node2D]:
	return PlaymateKidBehavior.find_peer_playmates(playmate if playmate != null else self)


func _find_uninvited_friends() -> Array[Node2D]:
	return _get_peer_playmates().filter(func(n: Node2D) -> bool: return not n.get("is_invited"))


func _get_active_base() -> Node2D:
	return PlaymateKidBehavior.find_active_base(self)

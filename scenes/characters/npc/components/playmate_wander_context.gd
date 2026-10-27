class_name PlaymateWanderContext
extends Node2D

## Shared home/peer context for ambient behavior, separate from movement decisions.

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
	var owner = playmate.get("home_owner")
	if owner is String and not owner.is_empty():
		pname = owner
	var house: Node2D = PlaymateKidBehavior.find_assigned_house(self, pname)
	if house != null:
		_assigned_house = house
		home_position = _door_of(_assigned_house)

func _on_playmate_stuck() -> void:
	# Ambient recovery must never replace a Taguan hiding or base-running goal.
	if playmate == null or playmate.get("taguan_state") != 0:
		return
	_wander_timer = 0.5
	_pick_next_exploration_leg()

func _ensure_playmate() -> CharacterBody2D:
	if playmate == null:
		playmate = get_parent() as CharacterBody2D
	if playmate != null and home_position == Vector2.ZERO:
		if _assigned_house != null:
			home_position = _door_of(_assigned_house)
		else:
			home_position = _get_pos(playmate)
	return playmate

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

## Overridden by the controller to choose the next ambient walk.
func _pick_next_exploration_leg() -> void:
	pass

class_name PartyCompanions
extends Node
## Owns the shared party and walks its members alongside the player.

signal member_joined
signal disbanded

const MAX_PLAYERS := 6
const UPDATE_INTERVAL := 0.20
const ROW_DISTANCE := 33.0
const FIRST_ROW := 44.0
const SIDE_DISTANCE := 23.0

@onready var player: Player = $"../Player"
@onready var taguan: TaguanMatchCoordinator = $"../TaguanMatchCoordinator"
var _invited: Array[Node2D] = []
var _following: Array[Node2D] = []
var _update_in := 0.0

func is_following(member: Node2D) -> bool:
	return _following.has(member)

func accepts(member: Node2D) -> bool:
	if not is_instance_valid(member): return false
	return member is Playmate or (member is BarrioResident and member.party_playmate)

func members() -> Array[Node2D]:
	return _invited.filter(func(member: Node2D) -> bool: return is_instance_valid(member))

func has_member(member: Node2D) -> bool:
	return _invited.has(member)

func invite(member: Node2D) -> bool:
	if not accepts(member) or has_member(member) or members().size() + 1 >= MAX_PLAYERS:
		return false
	_invited.append(member)
	member_joined.emit()
	return true

func disband() -> void:
	taguan.clear_playmate_invitations()
	for member in members():
		if member is Playmate and member.is_invited: member.clear_invitation()
		if _following.has(member): _release(member)
	_following.clear()
	_invited.clear()
	disbanded.emit()

func _physics_process(delta: float) -> void:
	_update_in -= delta
	if _update_in > 0.0: return
	_update_in = UPDATE_INTERVAL
	var companions: Array[Node2D] = []
	var exploring := taguan.phase == TaguanMatchCoordinator.MatchPhase.IDLE
	if exploring:
		for member in members():
			if member.is_visible_in_tree() and (not member is Playmate or (member.taguan_state == Playmate.TaguanState.IDLE and not member.is_invited)):
				companions.append(member)
	for member in _following:
		if is_instance_valid(member) and not companions.has(member):
			_release(member)
	_following = companions
	if companions.is_empty(): return

	var heading := Direction8.to_vector(player.facing_direction)
	var space := player.get_world_2d().direct_space_state
	for slot in companions.size():
		var member := companions[slot]
		var row := FIRST_ROW + ROW_DISTANCE * floorf(slot / 2.0)
		var side := -SIDE_DISTANCE if slot % 2 == 0 else SIDE_DISTANCE
		var trailing := player.global_position - heading * row
		var goal := trailing + heading.orthogonal() * side
		if not PlaymatePathPlanner.is_segment_clear(player.global_position, goal, space):
			goal = trailing
		if not PlaymatePathPlanner.is_segment_clear(player.global_position, goal, space):
			goal = player.global_position - heading * (26.0 + 12.0 * slot)
		if not PlaymatePathPlanner.is_segment_clear(player.global_position, goal, space):
			goal = member.global_position
		_follow(member, goal)

func _follow(member: Node2D, goal: Vector2) -> void:
	var distance := member.global_position.distance_to(goal)
	if member is Playmate:
		var wander := member.wander_controller as PlaymateWanderController
		if not wander.party_following:
			member.stop_movement()
			wander.party_following = true
		if distance <= 12.0:
			if member.has_target: member.stop_movement()
		else:
			member.move_to(goal, distance > 90.0 or player.velocity.length() > member.walk_speed + 8.0)
	elif member is BarrioResident:
		var speed := maxf(player.speed, player.velocity.length() + 12.0)
		if distance > 100.0: speed = maxf(speed, player.sprint_speed)
		member.follow_party(goal, speed)

func _release(member: Node2D) -> void:
	if member is Playmate:
		member.wander_controller.party_following = false
		# Taguan already owns movement for its active participants.
		if member.taguan_state == Playmate.TaguanState.IDLE and not member.is_invited:
			member.stop_movement()
	elif member is BarrioResident:
		member.stop_following_party()

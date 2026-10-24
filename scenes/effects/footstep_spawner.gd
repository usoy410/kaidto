class_name FootstepSpawner
extends RefCounted

## Spawns dynamic footstep sound markers and triggers Call of Duty style screen directional cues.
##
## Rules:
## 1. Strictly active ONLY when Tagu-taguan match is currently on (COUNTING or SEEKING).
## 2. Emits directional screen sound cues via FootstepIndicatorOverlay pointing to footstep sound origin.
## 3. Registers FootstepCue markers for NPC Seeker AI hearing without leaving ground footprint decals.

const FootstepCueScene = preload("res://scenes/effects/footstep_cue.gd")

var step_distance_threshold: float = 34.0
var sprint_step_distance_threshold: float = 26.0

var _last_position: Vector2 = Vector2.ZERO
var _accumulated_distance: float = 0.0
var _is_initialized: bool = false


## Evaluates movement distance and triggers sound cues if Tagu-taguan is active.
func process_steps(character: Node2D, is_sprinting: bool, facing_vector: Vector2) -> void:
	if character == null:
		return

	var current_pos: Vector2 = character.global_position
	if not _is_initialized:
		_last_position = current_pos
		_is_initialized = true
		return

	var dist := current_pos.distance_to(_last_position)
	_last_position = current_pos

	if dist <= 0.2 or dist > 150.0:
		return

	# Strictly only trigger cues during active Tagu-taguan games
	if not is_taguan_match_active(character):
		_accumulated_distance = 0.0
		return

	_accumulated_distance += dist
	var threshold := sprint_step_distance_threshold if is_sprinting else step_distance_threshold

	if _accumulated_distance >= threshold:
		_accumulated_distance = 0.0
		_spawn_cue(character, current_pos, facing_vector)
		_notify_screen_overlay(character, current_pos)


func _spawn_cue(character: Node2D, pos: Vector2, facing_dir: Vector2) -> void:
	var cue := FootstepCueScene.new()
	cue.global_position = pos + Vector2(0, -4.0)

	var target_parent: Node = null
	if character.is_inside_tree() and character.get_tree() != null and character.get_tree().current_scene != null:
		target_parent = character.get_tree().current_scene
	elif character.get_parent() != null:
		target_parent = character.get_parent()
	else:
		target_parent = character

	target_parent.add_child(cue)
	cue.setup(character, facing_dir)


func _notify_screen_overlay(character: Node2D, pos: Vector2) -> void:
	var overlays: Array[Node] = []
	if character.is_inside_tree() and character.get_tree() != null:
		overlays = character.get_tree().get_nodes_in_group("footstep_indicator_overlays")

	if overlays.is_empty() and character.get_parent() != null:
		var p: Node = character.get_parent()
		while p != null:
			for child in p.get_children():
				if child.is_in_group("footstep_indicator_overlays"):
					overlays.append(child)
				elif child.has_node("FootstepIndicatorOverlay"):
					overlays.append(child.get_node("FootstepIndicatorOverlay"))
				elif child.get("footstep_indicator_overlay") != null:
					overlays.append(child.get("footstep_indicator_overlay"))
			p = p.get_parent()

	for overlay in overlays:
		if overlay != null and overlay.has_method("trigger_footstep_cue"):
			overlay.trigger_footstep_cue(pos, character)


## Checks if a Tagu-taguan match is actively in progress.
static func is_taguan_match_active(node: Node) -> bool:
	if node == null:
		return false
	var coordinators: Array[Node] = []
	if node.is_inside_tree() and node.get_tree() != null:
		coordinators = node.get_tree().get_nodes_in_group("taguan_coordinators")
	if coordinators.is_empty() and node.get_parent() != null:
		var p: Node = node.get_parent()
		while p != null:
			for child in p.get_children():
				if child.is_in_group("taguan_coordinators"):
					coordinators.append(child)
			p = p.get_parent()
	for coord in coordinators:
		var p = coord.get("phase")
		if p != null and (int(p) == 2 or int(p) == 3):
			return true
	return false


## Line of sight check between player and target character.
static func can_player_see_target(player: Node2D, target: Node2D) -> bool:
	var coord := NodeUtils.find_taguan_coordinator(player)
	if coord != null and coord.get("taya") == player and int(coord.get("phase")) in [2, 3]:
		return int(coord.get("phase")) == 3 and PlayerSeekerSight.can_see(player, target)
	if player == null or target == null:
		return false
	if "is_hidden" in target and target.is_hidden:
		return false

	var fvec: Vector2 = Direction8.to_vector(player.facing_direction) if "facing_direction" in player else Vector2.DOWN
	var to_target: Vector2 = target.global_position - player.global_position
	var dist: float = to_target.length()
	var with_fl: bool = bool(player.get("flashlight_on")) if "flashlight_on" in player else false
	var max_dist: float = 240.0 if with_fl else 180.0

	if dist > max_dist:
		return false

	var half_fov: float = deg_to_rad(45.0 if not with_fl else 55.0)
	var angle_diff: float = absf(wrapf(to_target.angle() - fvec.angle(), -PI, PI))
	if angle_diff > half_fov:
		return false

	if not player.is_inside_tree() or player.get_world_2d() == null:
		return true
	var space_state := player.get_world_2d().direct_space_state
	if space_state == null:
		return true

	var query := PhysicsRayQueryParameters2D.create(player.global_position, target.global_position, 1)
	var exclude_rids: Array[RID] = []
	if player is CollisionObject2D:
		exclude_rids.append((player as CollisionObject2D).get_rid())
	if target is CollisionObject2D:
		exclude_rids.append((target as CollisionObject2D).get_rid())
	query.exclude = exclude_rids

	return space_state.intersect_ray(query).is_empty()

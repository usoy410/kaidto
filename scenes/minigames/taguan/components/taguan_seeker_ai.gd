class_name TaguanSeekerAI
extends RefCounted

## Coordinates autonomous Seeker patrol sweeps, vision cone alignment, and hider sneak attempts.
##
## Offloads intelligent patrol point selection, sound detection, and look-around sweeps (<150 lines).

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")

var seeker_scan_timer: float = 0.0
var seeker_is_scanning: bool = false
var patrol_spots_visited: int = 0
var sneak_attempt_timer: float = 3.0


## Resets AI state for the seeking phase.
func reset() -> void:
	seeker_scan_timer = 0.0
	seeker_is_scanning = false
	patrol_spots_visited = 0
	sneak_attempt_timer = 3.0


## Checks line-of-sight and sound/footstep triggers from the Seeker towards active hiders.
## Returns the first spotted hider or null (for backward compatibility).
func check_sight_and_sound(
	taya: Node2D,
	hiders: Array[Node2D],
	saved_hiders: Array[Node2D],
	caught_hiders: Array[Node2D]
) -> Node2D:
	var list := check_sight_and_sound_all(taya, hiders, saved_hiders, caught_hiders)
	return list[0] if not list.is_empty() else null


## Checks line-of-sight and sound/footstep triggers, returning an Array[Node2D] of all spotted hiders.
func check_sight_and_sound_all(
	taya: Node2D,
	hiders: Array[Node2D],
	saved_hiders: Array[Node2D],
	caught_hiders: Array[Node2D]
) -> Array[Node2D]:
	var spotted_list: Array[Node2D] = []
	if not (taya is PlaymateScript):
		var p_spotted := check_player_seeker_sight(taya, hiders, saved_hiders, caught_hiders)
		if p_spotted != null:
			spotted_list.append(p_spotted)
		return spotted_list

	# 1. Line-of-sight check via SeekerVisionCone for all active hiders
	for h in hiders:
		if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
			continue
		if taya.vision_cone != null and taya.vision_cone.can_see_target(h):
			spotted_list.append(h)

	if not spotted_list.is_empty():
		return spotted_list

	# 2. Sound / Rustling footsteps check: if a hider is moving nearby, turn towards them and investigate
	for h in hiders:
		if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
			continue
		if ("is_hidden" not in h or not h.is_hidden):
			var is_moving_fast: bool = false
			if "velocity" in h and h.velocity is Vector2:
				is_moving_fast = (h.velocity as Vector2).length_squared() > 1000.0
			elif "is_sprinting" in h:
				is_moving_fast = bool(h.is_sprinting)

			var dist: float = taya.global_position.distance_to(h.global_position)
			if (is_moving_fast and dist < 140.0) or (dist < 85.0 and "velocity" in h and (h.velocity as Vector2).length_squared() > 80.0):
				var dir_to_h := (h.global_position - taya.global_position).normalized()
				taya.facing_direction = Direction8.from_vector(dir_to_h)
				if taya.vision_cone != null:
					taya.vision_cone.align_to_direction(taya.facing_direction)
					if taya.vision_cone.can_see_target(h):
						spotted_list.append(h)
						return spotted_list
				# Heard footsteps: guess location and walk over to investigate
				if not taya.has_target:
					seeker_is_scanning = false
					taya.move_to(h.global_position, false)
				break

	# 3. Check for nearby FootstepCue markers to investigate sound origin
	var cues: Array = []
	if taya.is_inside_tree() and taya.get_tree() != null:
		cues = taya.get_tree().get_nodes_in_group("footstep_cues")
	elif taya.get_parent() != null:
		for child in taya.get_parent().get_children():
			if child.is_in_group("footstep_cues"):
				cues.append(child)

	for cue in cues:
		if cue is Node2D and is_instance_valid(cue):
			var src: Node2D = cue.get("source_character")
			if src != null and src != taya and not saved_hiders.has(src) and not caught_hiders.has(src):
				if taya.global_position.distance_to(cue.global_position) < 120.0:
					var to_cue: Vector2 = (cue.global_position - taya.global_position).normalized()
					taya.facing_direction = Direction8.from_vector(to_cue)
					if taya.vision_cone != null:
						taya.vision_cone.align_to_direction(taya.facing_direction)
						if taya.vision_cone.can_see_target(src):
							spotted_list.append(src)
							return spotted_list
					# Move to the footstep cue to check it out
					if not taya.has_target:
						seeker_is_scanning = false
						taya.move_to(cue.global_position, false)
					break

	return spotted_list


## Line-of-sight detection when the Player is the Seeker.
func check_player_seeker_sight(player: Node2D, hiders: Array[Node2D], saved: Array[Node2D], caught: Array[Node2D]) -> Node2D:
	if player == null: return null
	var fvec: Vector2 = Direction8.to_vector(player.facing_direction) if "facing_direction" in player else Vector2.DOWN
	var with_fl: bool = bool(player.get("flashlight_on")) if "flashlight_on" in player else false
	var max_dist: float = 240.0 if with_fl else 180.0
	for h in hiders:
		if h == null or h == player or saved.has(h) or caught.has(h): continue
		var d: float = player.global_position.distance_to(h.global_position)
		if d > max_dist: continue
		if "is_hidden" in h and h.is_hidden and d > 45.0 and not with_fl: continue
		var to_h := (h.global_position - player.global_position).normalized()
		if fvec.dot(to_h) < 0.2: continue
		if player.is_inside_tree():
			var space := player.get_world_2d().direct_space_state
			if space != null:
				var q := PhysicsRayQueryParameters2D.create(player.global_position, h.global_position, 1)
				q.exclude = [player.get_rid(), h.get_rid()] if (player is CollisionObject2D and h is CollisionObject2D) else []
				if not space.intersect_ray(q).is_empty(): continue
		return h
	return null


## Updates Seeker look-around scan sweeps and advances patrol routes.
func process_patrol_and_scan(taya: Node2D, base_pos: Vector2, bushes: Array, delta: float) -> void:
	if not (taya is PlaymateScript) or taya.has_target:
		return
	if seeker_is_scanning:
		seeker_scan_timer -= delta
		if seeker_scan_timer <= 0.0:
			seeker_is_scanning = false
			var patrol_spot := find_intelligent_patrol_point(base_pos, bushes)
			if patrol_spot != Vector2.ZERO:
				taya.move_to(patrol_spot, false)
	else:
		seeker_is_scanning = true
		seeker_scan_timer = randf_range(2.0, 3.2)
		patrol_spots_visited += 1
		# Naturally glance slightly left or right while paused
		var cur_ang := Direction8.to_angle(taya.facing_direction)
		var glance_offset := 0.785 * (1.0 if randf() < 0.5 else -1.0)
		taya.facing_direction = Direction8.from_vector(Vector2.from_angle(cur_ang + glance_offset))
		if taya.vision_cone != null:
			taya.vision_cone.align_to_direction(taya.facing_direction)

## Triggers occasional sneaky dashes toward base for hiders when the Seeker wanders far.
func process_hider_sneaking(hiders: Array[Node2D], saved: Array[Node2D], caught: Array[Node2D], chase_target: Node2D, taya_pos: Vector2, base_pos: Vector2, delta: float) -> void:
	sneak_attempt_timer -= delta
	if sneak_attempt_timer <= 0.0:
		sneak_attempt_timer = randf_range(4.0, 7.0)
		if taya_pos.distance_to(base_pos) > 130.0:
			for h in hiders:
				if h is PlaymateScript and not saved.has(h) and not caught.has(h) and h != chase_target and not h.has_target:
					if randf() < 0.45: h.move_to(base_pos, true); break

## Intelligently selects a patrol point: guards base periodically, checks bushes, or sectors.
func find_intelligent_patrol_point(base_pos: Vector2, bushes: Array) -> Vector2:
	if base_pos == Vector2.ZERO: return Vector2.ZERO
	if patrol_spots_visited % 3 == 0: return base_pos + Vector2(randf_range(-35.0, 35.0), randf_range(20.0, 45.0))
	var valid_bushes: Array[Node2D] = []
	for b in bushes:
		var n2d := b as Node2D
		if n2d != null and n2d.global_position.distance_to(base_pos) >= 50.0 and n2d.global_position.distance_to(base_pos) <= 260.0:
			valid_bushes.append(n2d)
	if not valid_bushes.is_empty():
		return valid_bushes[randi() % valid_bushes.size()].global_position + Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
	var angle := randf() * TAU
	return base_pos + Vector2(cos(angle), sin(angle)) * randf_range(70.0, 200.0)

## Computes predictive interception lead vector cutting off a runner racing toward base.
func calculate_lead_interception_point(taya_pos: Vector2, runner_pos: Vector2, runner_vel: Vector2, base_pos: Vector2) -> Vector2:
	if base_pos == Vector2.ZERO: return runner_pos
	if runner_vel.length_squared() > 1000.0:
		var lead_t := clampf(runner_pos.distance_to(base_pos) / 320.0, 0.2, 0.65)
		return base_pos.lerp(runner_pos + runner_vel.normalized() * 32.0, lead_t)
	return base_pos

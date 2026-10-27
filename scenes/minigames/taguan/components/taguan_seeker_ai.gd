class_name TaguanSeekerAI
extends RefCounted
## Coordinates Seeker patrol sweeps, sound detection, and hider sneak attempts.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")

var hearing := TaguanHearing.new()

var seeker_scan_timer: float = 0.0
var seeker_is_scanning: bool = false
var patrol_spots_visited: int = 0
var sneak_attempt_timer: float = 3.0

## Resets AI state for the seeking phase.
func reset() -> void:
	hearing.reset()
	seeker_scan_timer = 0.0
	seeker_is_scanning = false
	patrol_spots_visited = 0
	sneak_attempt_timer = 3.0

## Checks line-of-sight and sound/footstep triggers from the Seeker towards active hiders.
## Returns the first spotted hider or null (for backward compatibility).
func check_sight_and_sound(taya: Node2D, hiders: Array[Node2D], saved_hiders: Array[Node2D], caught_hiders: Array[Node2D]) -> Node2D:
	var list := check_sight_and_sound_all(taya, hiders, saved_hiders, caught_hiders)
	return list[0] if not list.is_empty() else null

## Checks line-of-sight and sound/footstep triggers, returning an Array[Node2D] of all spotted hiders.
func check_sight_and_sound_all(taya: Node2D, hiders: Array[Node2D], saved_hiders: Array[Node2D], caught_hiders: Array[Node2D]) -> Array[Node2D]:
	var spotted_list: Array[Node2D] = []
	if not (taya is PlaymateScript):
		var p_spotted := check_player_seeker_sight(taya, hiders, saved_hiders, caught_hiders)
		if p_spotted != null:
			spotted_list.append(p_spotted)
		return spotted_list

	for h in hiders:
		if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
			continue
		if taya.vision_cone != null and taya.vision_cone.can_see_target(h):
			spotted_list.append(h)

	if not spotted_list.is_empty():
		return spotted_list

	var heard := hearing.investigate(taya, hiders, saved_hiders, caught_hiders)
	if heard != null: spotted_list.append(heard)
	if taya.has_target: seeker_is_scanning = false

	return spotted_list

## Line-of-sight detection when the Player is the Seeker.
func check_player_seeker_sight(player: Node2D, hiders: Array[Node2D], saved: Array[Node2D], caught: Array[Node2D]) -> Node2D:
	for h in hiders:
		if h == player or saved.has(h) or caught.has(h): continue
		if PlayerSeekerSight.can_see(player, h): return h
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
					if randf() < 0.45: h.move_to(base_pos + Vector2(0, 28), true); break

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

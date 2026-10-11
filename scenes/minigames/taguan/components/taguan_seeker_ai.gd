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
func check_sight_and_sound(
	taya: Node2D,
	hiders: Array[Node2D],
	saved_hiders: Array[Node2D],
	caught_hiders: Array[Node2D]
) -> Node2D:
	if not (taya is PlaymateScript):
		return null

	for h in hiders:
		if h == null or h == taya or saved_hiders.has(h) or caught_hiders.has(h):
			continue

		# 1. Line-of-sight check via SeekerVisionCone
		if taya.vision_cone != null and taya.vision_cone.can_see_target(h):
			return h

		# 2. Sound / Rustling footsteps check
		if ("is_hidden" not in h or not h.is_hidden):
			var is_moving_fast: bool = false
			if "velocity" in h and h.velocity is Vector2:
				is_moving_fast = (h.velocity as Vector2).length_squared() > 1200.0
			elif "is_sprinting" in h:
				is_moving_fast = bool(h.is_sprinting)

			if is_moving_fast:
				var dist: float = taya.global_position.distance_to(h.global_position)
				if dist < 120.0:
					var to_h := h.global_position - taya.global_position
					taya.facing_direction = Direction8.from_vector(to_h)
					if taya.vision_cone != null:
						taya.vision_cone.align_to_direction(taya.facing_direction)
						if taya.vision_cone.can_see_target(h):
							return h

	return null


## Updates Seeker look-around scan sweeps and advances patrol routes.
func process_patrol_and_scan(taya: Node2D, base_pos: Vector2, bushes: Array, delta: float) -> void:
	if not (taya is PlaymateScript) or taya.has_target:
		return

	if seeker_is_scanning:
		seeker_scan_timer -= delta
		if seeker_scan_timer > 0.8:
			var cur_ang := Direction8.to_angle(taya.facing_direction)
			taya.facing_direction = Direction8.from_vector(Vector2.from_angle(cur_ang - 0.75))
			if taya.vision_cone != null:
				taya.vision_cone.align_to_direction(taya.facing_direction)
		elif seeker_scan_timer > 0.0:
			var cur_ang := Direction8.to_angle(taya.facing_direction)
			taya.facing_direction = Direction8.from_vector(Vector2.from_angle(cur_ang + 1.5))
			if taya.vision_cone != null:
				taya.vision_cone.align_to_direction(taya.facing_direction)
		else:
			seeker_is_scanning = false
			var patrol_spot := find_intelligent_patrol_point(base_pos, bushes)
			if patrol_spot != Vector2.ZERO:
				taya.move_to(patrol_spot, false)
	else:
		seeker_is_scanning = true
		seeker_scan_timer = randf_range(1.4, 2.2)
		patrol_spots_visited += 1


## Triggers occasional sneaky dashes toward base for hiders when the Seeker wanders far.
func process_hider_sneaking(
	hiders: Array[Node2D],
	saved_hiders: Array[Node2D],
	caught_hiders: Array[Node2D],
	current_chase_target: Node2D,
	taya_pos: Vector2,
	base_pos: Vector2,
	delta: float
) -> void:
	sneak_attempt_timer -= delta
	if sneak_attempt_timer <= 0.0:
		sneak_attempt_timer = randf_range(4.0, 7.0)
		if taya_pos.distance_to(base_pos) > 130.0:
			for h in hiders:
				if h is PlaymateScript and not saved_hiders.has(h) and not caught_hiders.has(h):
					if h != current_chase_target and not h.has_target:
						if randf() < 0.45:
							h.move_to(base_pos, true)
							break


## Intelligently selects a patrol point: guards base periodically, checks bushes, or sectors.
func find_intelligent_patrol_point(base_pos: Vector2, bushes: Array) -> Vector2:
	if base_pos == Vector2.ZERO:
		return Vector2.ZERO

	if patrol_spots_visited % 3 == 0:
		var guard_offset := Vector2(randf_range(-35.0, 35.0), randf_range(20.0, 45.0))
		return base_pos + guard_offset

	var valid_bushes: Array[Node2D] = []
	for b in bushes:
		var node2d := b as Node2D
		if node2d != null:
			var d := node2d.global_position.distance_to(base_pos)
			if d >= 50.0 and d <= 260.0:
				valid_bushes.append(node2d)

	if not valid_bushes.is_empty():
		var chosen: Node2D = valid_bushes[randi() % valid_bushes.size()]
		var offset := Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
		return chosen.global_position + offset

	var angle := randf() * TAU
	var dist := randf_range(70.0, 200.0)
	return base_pos + Vector2(cos(angle), sin(angle)) * dist

class_name ContextSteerer
extends RefCounted

## Context Steering engine for NPC obstacle avoidance, target following, and threat evasion.
##
## Evaluates sensory radar rays using Interest and Danger maps:
## 1. Interest Map: Weights candidate directions aligned with the navigation goal.
## 2. Danger Map: Penalizes directions obstructed by collision geometry.
## 3. Direction Synthesis: Blends unblocked interest rays with temporal smoothing for natural curves.

## Weight factor scaling obstacle danger penalties against interest.
var danger_weight: float = 1.35

## Danger bleed factor applied to neighboring whiskers to prevent clipping wall corners.
var neighbor_bleed: float = 0.35

## Minimum net clearance threshold required to consider a direction viable.
var clearance_threshold: float = 0.05

## Smoothing rate for temporal direction blending (higher = crisper, lower = smoother).
var smoothing_speed: float = 12.0

## Cached smoothed steering direction vector.
var _smoothed_direction: Vector2 = Vector2.ZERO


## Resets internal smoothing state.
func reset() -> void:
	_smoothed_direction = Vector2.ZERO


## Evaluates radar scan results against the desired goal direction and returns the optimal move vector.
func compute_context_direction(
	desired_dir: Vector2,
	radar_results: Array[Dictionary],
	delta: float,
	last_collision_normal: Vector2 = Vector2.ZERO
) -> Vector2:
	if desired_dir.is_zero_approx():
		_smoothed_direction = Vector2.ZERO
		return Vector2.ZERO

	var target_norm := desired_dir.normalized()
	if radar_results.is_empty():
		return _apply_slide_and_smooth(target_norm, last_collision_normal, delta)

	var ray_count := radar_results.size()
	var raw_dangers: Array[float] = []
	for res in radar_results:
		raw_dangers.append(res.get("danger", 0.0))

	# 1. Bleed danger to immediate neighbors to prevent edge-clipping
	var effective_dangers: Array[float] = []
	var center_blocked := false
	for i in ray_count:
		var d: float = raw_dangers[i]
		var left_d: float = raw_dangers[i - 1] if i > 0 else 0.0
		var right_d: float = raw_dangers[i + 1] if i < ray_count - 1 else 0.0
		var max_neighbor := maxf(left_d, right_d)
		var eff := clampf(d + max_neighbor * neighbor_bleed, 0.0, 1.0)
		effective_dangers.append(eff)
		if radar_results[i]["direction"].dot(target_norm) > 0.92 and eff > 0.35:
			center_blocked = true

	# 2. Find best open candidate direction
	var net_scores: Array[float] = []
	var max_score := -1.0
	var best_open_dir := target_norm

	for i in ray_count:
		var ray_dir: Vector2 = radar_results[i]["direction"]
		var danger: float = effective_dangers[i]
		var alignment := ray_dir.dot(target_norm)
		var interest := maxf(0.0, alignment)
		var net := maxf(0.0, interest - danger * danger_weight)
		if danger > 0.8:
			net = 0.0
		net_scores.append(net)

		if net > max_score:
			max_score = net
			best_open_dir = ray_dir

	# 3. Direction synthesis: when forward path is blocked, cluster on winning side of obstacle
	var net_vector := Vector2.ZERO
	var bias_sign := 1.0
	var cross_val := target_norm.cross(best_open_dir)
	if absf(cross_val) > 0.01:
		bias_sign = signf(cross_val)

	for i in ray_count:
		var ray_dir: Vector2 = radar_results[i]["direction"]
		var score: float = net_scores[i]
		if score > clearance_threshold:
			if center_blocked:
				var r_cross := target_norm.cross(ray_dir)
				if r_cross * bias_sign >= -0.01:
					net_vector += ray_dir * score
			else:
				net_vector += ray_dir * score

	# 4. Handle dead-ahead obstruction (all forward rays blocked)
	if net_vector.is_zero_approx():
		net_vector = _resolve_dead_ahead_block(radar_results, target_norm, last_collision_normal)

	var final_raw := net_vector.normalized() if not net_vector.is_zero_approx() else target_norm
	return _apply_slide_and_smooth(final_raw, last_collision_normal, delta)


## Finds an escape vector when forward path is completely occluded.
func _resolve_dead_ahead_block(
	radar_results: Array[Dictionary],
	target_norm: Vector2,
	collision_normal: Vector2
) -> Vector2:
	if not collision_normal.is_zero_approx():
		var slide := target_norm.slide(collision_normal)
		if slide.length_squared() > 0.01:
			return slide.normalized()

	# Pick the ray with lowest danger among all scanned whiskers
	var min_danger := 999.0
	var best_escape := target_norm.orthogonal()
	for res in radar_results:
		var d: float = res.get("danger", 0.0)
		if d < min_danger:
			min_danger = d
			best_escape = res["direction"]

	return best_escape


## Applies physical slide projection and blends temporally for smooth steering curves.
func _apply_slide_and_smooth(dir: Vector2, collision_norm: Vector2, delta: float) -> Vector2:
	var adjusted := dir
	if not collision_norm.is_zero_approx() and adjusted.dot(collision_norm) < 0.0:
		var slide := adjusted.slide(collision_norm)
		if slide.length_squared() > 0.01:
			adjusted = slide.normalized()

	if _smoothed_direction.is_zero_approx() or delta <= 0.0:
		_smoothed_direction = adjusted
	else:
		var weight := clampf(smoothing_speed * delta, 0.0, 1.0)
		_smoothed_direction = _smoothed_direction.lerp(adjusted, weight).normalized()

	return _smoothed_direction

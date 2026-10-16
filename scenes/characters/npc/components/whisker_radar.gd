class_name WhiskerRadar
extends RefCounted

## Multi-whisker sensory radar array for NPC obstacle detection and surround awareness.
##
## Projects a fan of forward and lateral raycast whiskers against world collision geometry
## to detect walls, rocks, and obstacles before physical contact occurs.
## Visualized in 'NPC Sensing & Steering Prototype' with blue open beams and red collision hits.

## Total number of forward-spanning whisker rays (matches 11-beam radar in prototype diagram).
var whisker_count: int = 11

## Half-spread angle of the forward whisker fan in radians (55 degrees, spanning 110 degrees total).
var spread_angle: float = deg_to_rad(55.0)

## Length in pixels of the forward-most sensing whisker at base speed.
var forward_whisker_length: float = 36.0

## Length in pixels of the angled flank whiskers at base speed.
var side_whisker_length: float = 26.0

## Length in pixels of the wide lateral whiskers at base speed.
var lateral_whisker_length: float = 20.0

## Angle of wide lateral whiskers for cornering and perimeter awareness.
var lateral_angle: float = deg_to_rad(80.0)

## Collision mask layer for environment geometry (Layer 1 by default).
var collision_mask: int = 1

## Reference sprint speed for dynamic lookahead scaling.
var max_speed_reference: float = 200.0

## Cached results from the latest radar scan for debug rendering and context evaluation.
var latest_scan_results: Array[Dictionary] = []


## Casts the multi-whisker array from origin along forward_dir against the 2D physics space.
## Scales whisker lookahead dynamically based on current movement speed (Speed-Adaptive Whisker Scaling).
func cast_whiskers(
	origin: Vector2,
	forward_dir: Vector2,
	space_state: PhysicsDirectSpaceState2D,
	exclude_rids: Array[RID] = [],
	current_speed: float = 0.0
) -> Array[Dictionary]:
	latest_scan_results.clear()
	if forward_dir.is_zero_approx():
		return latest_scan_results

	var speed_scale := clampf(lerpf(0.85, 1.55, current_speed / max_speed_reference), 0.8, 1.6) if current_speed > 10.0 else 1.0
	var base_dir := forward_dir.normalized()
	var ray_configs := _build_ray_configurations(base_dir, speed_scale)

	for config in ray_configs:
		var dir: Vector2 = config["direction"]
		var length: float = config["length"]
		var target_pos := origin + dir * length

		var hit_info := {
			"direction": dir,
			"length": length,
			"hit": false,
			"hit_point": target_pos,
			"hit_normal": Vector2.ZERO,
			"danger": 0.0,
			"origin": origin,
		}

		if space_state != null:
			var query := PhysicsRayQueryParameters2D.create(origin, target_pos, collision_mask, exclude_rids)
			query.collide_with_areas = false
			query.collide_with_bodies = true
			var hit := space_state.intersect_ray(query)

			if not hit.is_empty():
				var hit_pos: Vector2 = hit.get("position", target_pos)
				var hit_norm: Vector2 = hit.get("normal", Vector2.ZERO)
				var dist := origin.distance_to(hit_pos)
				var danger := clampf(1.0 - (dist / max(1.0, length)), 0.0, 1.0)

				hit_info["hit"] = true
				hit_info["hit_point"] = hit_pos
				hit_info["hit_normal"] = hit_norm
				hit_info["danger"] = danger

		latest_scan_results.append(hit_info)

	return latest_scan_results


## Builds ray directional vectors and lengths spanning the forward fan and lateral whiskers with speed scaling.
func _build_ray_configurations(base_dir: Vector2, speed_scale: float = 1.0) -> Array[Dictionary]:
	var configs: Array[Dictionary] = []
	var count := maxi(3, whisker_count)

	# 1. Forward fan whiskers: evenly distributed between -spread_angle and +spread_angle
	for i in count:
		var t := float(i) / float(count - 1)
		var angle_offset := lerpf(-spread_angle, spread_angle, t)
		var dir := base_dir.rotated(angle_offset)

		# Taper length smoothly from center whisker to flank whiskers
		var center_factor := 1.0 - absf(angle_offset) / spread_angle
		var length := lerpf(side_whisker_length, forward_whisker_length, center_factor) * speed_scale
		configs.append({"direction": dir, "length": length})

	# 2. Wide lateral awareness whiskers (left and right) for wall hugging and corner exits
	configs.append({"direction": base_dir.rotated(-lateral_angle), "length": lateral_whisker_length * speed_scale})
	configs.append({"direction": base_dir.rotated(lateral_angle), "length": lateral_whisker_length * speed_scale})

	return configs


## Returns the cached scan results formatted for visual canvas rendering.
func get_debug_whiskers() -> Array[Dictionary]:
	return latest_scan_results

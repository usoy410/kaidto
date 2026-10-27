class_name TaguanHidingPlanner
extends RefCounted

## Coordinates intelligent barrio hiding spot selection, obstacle occlusions, and hider distribution.
##
## Offloads hiding spot calculation, behind-prop vantage points, and hiding arrival states (<150 lines).

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")

## Stores assigned destination coordinates for each participating hider.
var assigned_spots: Dictionary = {}


## Clears cached hiding spot assignments.
func reset() -> void:
	assigned_spots.clear()


## Evaluates all props and bushes in the barrio scene to build diverse, smart hiding spots.
func plan_hiding_spots(hiders: Array[Node2D], base_pos: Vector2, tree: SceneTree) -> void:
	assigned_spots.clear()
	if hiders.is_empty():
		return

	var candidate_positions: Array[Vector2] = []

	# 1. Gather all Hiding Bush props
	if tree != null:
		for bush in tree.get_nodes_in_group("bushes"):
			if bush is Node2D:
				var dist: float = bush.global_position.distance_to(base_pos)
				if dist >= 100.0:
					var jitter := Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 6.0))
					candidate_positions.append(bush.global_position + jitter)

		# 2. Gather solid obstacle props (Large Trees, Houses, Rocks) to hide BEHIND relative to base
		for prop in tree.get_nodes_in_group("props"):
			var prop_2d := prop as Node2D
			if prop_2d != null and not prop_2d.is_in_group("bushes") and not prop_2d.is_in_group("taguan_base_spots"):
				var dist: float = prop_2d.global_position.distance_to(base_pos)
				if dist >= 110.0:
					var away_dir: Vector2 = (prop_2d.global_position - base_pos).normalized()
					var offset_dist: float = 38.0
					var pname := prop_2d.name.to_lower()
					if "house" in pname:
						offset_dist = 60.0
					elif "rock" in pname:
						offset_dist = 28.0
					candidate_positions.append(prop_2d.global_position + away_dir * offset_dist)

	# 3. Fallback positions if scene lacks enough mapped props
	while candidate_positions.size() < hiders.size() * 2:
		var angle := randf() * TAU
		var dist := randf_range(130.0, 240.0)
		candidate_positions.append(base_pos + Vector2(cos(angle), sin(angle)) * dist)

	# 4. Shuffle candidates so hiders never choose predictable identical spots
	candidate_positions.shuffle()

	# 5. Assign one unique spot per hider and initiate sprint
	for h in hiders:
		if h == null: continue
		var spot = TaguanSpotSelector.choose(h, candidate_positions, assigned_spots, base_pos, tree)
		if spot == null:
			if h.has_method("stop_movement"): h.stop_movement()
			continue # No valid destination is better than pretending to hide inside a wall.
		assigned_spots[h] = spot
		if h is PlaymateScript: h.taguan_state = PlaymateScript.TaguanState.HIDING
		if h.has_method("move_to"): h.move_to(spot, true)


## Monitors active hiders moving toward their spots; transitions to HIDDEN once arrived.
func process_hiders_arrival(hiders: Array[Node2D], base_pos: Vector2) -> void:
	for h in hiders:
		if h == null or not assigned_spots.has(h):
			continue
		if h is PlaymateScript and h.taguan_state == PlaymateScript.TaguanState.HIDING:
			var target_pos: Vector2 = assigned_spots[h]
			var dist := h.global_position.distance_to(target_pos)
			if dist <= 26.0:
				h.taguan_state = PlaymateScript.TaguanState.HIDDEN
				h.stop_movement()
				# Face toward base or forward path to watch for Seeker
				var to_base := (base_pos - h.global_position).normalized()
				h.facing_direction = Direction8.from_vector(to_base)


## Checks if Seeker wanders dangerously close to a hidden NPC; triggers panic dash to base.
func process_hider_danger(
	hiders: Array[Node2D],
	saved_hiders: Array[Node2D],
	caught_hiders: Array[Node2D],
	taya_pos: Vector2,
	base_pos: Vector2,
	current_chase_target: Node2D
) -> Node2D:
	for h in hiders:
		if h == null or h == current_chase_target or saved_hiders.has(h) or caught_hiders.has(h):
			continue
		if h is PlaymateScript and h.taguan_state == PlaymateScript.TaguanState.HIDDEN:
			# If hidden inside a bush and concealed, stay put unless physically collided
			if "is_hidden" in h and h.is_hidden:
				continue
			var dist_to_taya := h.global_position.distance_to(taya_pos)
			if dist_to_taya < 52.0:
				h.taguan_state = PlaymateScript.TaguanState.RUNNING_TO_BASE
				var to_base: Vector2 = base_pos - h.global_position
				var to_taya: Vector2 = taya_pos - h.global_position
				if to_base.dot(to_taya) > 0.0 and dist_to_taya < 42.0 and h.has_method("flee_from"):
					h.flee_from(taya_pos, true)
				else:
					h.move_to(base_pos + Vector2(0, 28), true)
				return h
	return null

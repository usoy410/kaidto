class_name SeekerVisionCone
extends Node2D

## 2D Field-of-View (FOV) and Line-of-Sight (LoS) Vision Cone for Project Kaidto.
##
## Attached to Seeker / Taya AI (and future Barangay Tanod patrols) to detect hiders.
## Casts dynamic physics rays against world collision geometry (tree trunks, house walls, rocks)
## and respects HidingBush concealment flags to deliver authentic stealth gameplay.
## Visualized matching 'NPC Sensing and Steering Guide' with green LOS rays and red blocked/stealth indicators.

signal target_spotted(target: Node2D)
signal target_lost(target: Node2D)

@export_group("Vision Parameters")
@export_range(30.0, 180.0) var fov_angle_deg: float = 85.0
@export var view_distance: float = 220.0
@export_flags_2d_physics var collision_mask: int = 1
@export var scan_interval: float = 0.1

@export_group("Visualization")
@export var show_visual_cone: bool = true:
	set(value):
		show_visual_cone = value
		queue_redraw()

## Whether to render real-time Line-of-Sight rays and stealth indicators (matching steering guide).
@export var show_debug_los: bool = false:
	set(value):
		show_debug_los = value
		queue_redraw()

@export var cone_color: Color = Color(1.0, 0.94, 0.75, 0.14)
@export var cone_outline_color: Color = Color(1.0, 0.92, 0.65, 0.35)

@onready var flashlight: PointLight2D = get_node_or_null("Flashlight")

var facing_angle: float = 0.0:
	set(value):
		facing_angle = value
		if flashlight == null:
			flashlight = get_node_or_null("Flashlight")
		if flashlight != null:
			flashlight.rotation = facing_angle
		queue_redraw()

var visible_targets: Array[Node2D] = []
var debug_los_rays: Array[Dictionary] = []
var _scan_timer: float = 0.0


func _ready() -> void:
	z_index = 0
	if flashlight == null:
		flashlight = get_node_or_null("Flashlight")
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()
	queue_redraw()


func _on_visibility_changed() -> void:
	if flashlight == null:
		flashlight = get_node_or_null("Flashlight")
	if flashlight != null:
		flashlight.enabled = is_visible_in_tree()
		flashlight.rotation = facing_angle


func _physics_process(delta: float) -> void:
	_scan_timer += delta
	if _scan_timer >= scan_interval:
		_scan_timer = 0.0
		_scan_registered_targets()
		if show_debug_los:
			queue_redraw()


func _draw() -> void:
	if view_distance <= 0.0:
		return

	var half_fov := deg_to_rad(fov_angle_deg * 0.5)
	var start_angle := facing_angle - half_fov
	var end_angle := facing_angle + half_fov

	# 1. Draw 85-degree vision cone mesh
	if show_visual_cone:
		var segments := 18
		var points := PackedVector2Array([Vector2.ZERO])
		for i in range(segments + 1):
			var t := float(i) / float(segments)
			var angle := lerp_angle(start_angle, end_angle, t)
			points.append(Vector2(cos(angle), sin(angle)) * view_distance)

		if points.size() >= 3:
			draw_colored_polygon(points, cone_color)
			for i in range(1, points.size()):
				draw_line(points[i - 1], points[i], cone_outline_color, 1.0)
			draw_line(points[points.size() - 1], Vector2.ZERO, cone_outline_color, 1.0)

	# 2. Draw Line-of-Sight rays and stealth indicators (matching reference guide)
	if show_debug_los:
		# Draw FOV boundary rays
		var left_tip := Vector2(cos(start_angle), sin(start_angle)) * view_distance
		var right_tip := Vector2(cos(end_angle), sin(end_angle)) * view_distance
		draw_line(Vector2.ZERO, left_tip, Color(1.0, 1.0, 1.0, 0.4), 1.5)
		draw_line(Vector2.ZERO, right_tip, Color(1.0, 1.0, 1.0, 0.4), 1.5)

		for ray in debug_los_rays:
			var t_pos: Vector2 = to_local(ray["target_pos"])
			var reason: String = ray["reason"]

			if reason == "visible":
				# Green Line-of-Sight ray
				draw_line(Vector2.ZERO, t_pos, Color(0.2, 0.9, 0.3, 0.85), 2.0)
				draw_circle(t_pos, 4.0, Color(0.2, 0.9, 0.3, 0.9))
			elif reason == "behind_wall":
				# Red line to wall collision point + 'X' mark
				var hit_p: Vector2 = to_local(ray["hit_point"])
				draw_line(Vector2.ZERO, hit_p, Color(0.95, 0.25, 0.25, 0.8), 1.5)
				draw_line(hit_p + Vector2(-3, -3), hit_p + Vector2(3, 3), Color(1.0, 0.2, 0.2, 0.95), 2.0)
				draw_line(hit_p + Vector2(3, -3), hit_p + Vector2(-3, 3), Color(1.0, 0.2, 0.2, 0.95), 2.0)
			elif reason == "stealth_hidden":
				# Red stealth circle ring around concealing bush
				draw_line(Vector2.ZERO, t_pos, Color(1.0, 0.4, 0.4, 0.4), 1.0)
				draw_arc(t_pos, 16.0, 0, TAU, 16, Color(0.95, 0.25, 0.25, 0.9), 1.8)


## Aligns the vision cone to a Direction8 facing direction.
func align_to_direction(direction: Direction8.FacingDirection) -> void:
	facing_angle = Direction8.to_angle(direction)


## Aligns the vision cone towards a 2D aim vector.
func align_to_vector(direction_vector: Vector2) -> void:
	if direction_vector != Vector2.ZERO:
		facing_angle = direction_vector.angle()


## Evaluates target visibility and returns detailed diagnostics for steering and debug visualization.
func inspect_target_visibility(target: Node2D) -> Dictionary:
	var result := {
		"is_visible": false,
		"reason": "invalid_target",
		"hit_point": Vector2.ZERO,
		"target_pos": Vector2.ZERO,
	}
	if target == null:
		return result

	var target_pos := target.global_position if (target.global_position != Vector2.ZERO or target.position == Vector2.ZERO) else target.position
	var source_pos := global_position if (global_position != Vector2.ZERO or position == Vector2.ZERO) else position
	result["target_pos"] = target_pos

	# 1. Bush Concealment check
	if "is_hidden" in target and target.is_hidden:
		result["reason"] = "stealth_hidden"
		return result

	# 2. Distance threshold
	var to_target := target_pos - source_pos
	var dist_sq := to_target.length_squared()
	if dist_sq > (view_distance * view_distance) or dist_sq <= 1.0:
		result["reason"] = "out_of_range"
		return result

	# 3. 85° FOV check
	var target_angle := to_target.angle()
	var angle_diff := absf(wrapf(target_angle - facing_angle, -PI, PI))
	var half_fov := deg_to_rad(fov_angle_deg * 0.5)
	if angle_diff > half_fov:
		result["reason"] = "out_of_fov"
		return result

	# 4. Raycast for wall/rock occlusion
	if not is_inside_tree():
		result["is_visible"] = true
		result["reason"] = "visible"
		return result

	var space_state := get_world_2d().direct_space_state
	if space_state == null:
		result["is_visible"] = true
		result["reason"] = "visible"
		return result

	var query := PhysicsRayQueryParameters2D.create(source_pos, target_pos, collision_mask)
	var owner_node := get_parent()
	var exclude_rids: Array[RID] = []
	if owner_node is CollisionObject2D:
		exclude_rids.append(owner_node.get_rid())
	if target is CollisionObject2D:
		exclude_rids.append(target.get_rid())
	query.exclude = exclude_rids

	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		result["is_visible"] = true
		result["reason"] = "visible"
	else:
		result["reason"] = "behind_wall"
		result["hit_point"] = hit.get("position", target_pos)

	return result


## Evaluates whether a target is visible given FOV angle, distance, occlusion, and concealment.
func can_see_target(target: Node2D) -> bool:
	return inspect_target_visibility(target)["is_visible"]


## Scans all potential targets in the scene tree belonging to 'hiders' or 'players' groups.
func _scan_registered_targets() -> void:
	var potential_targets: Array[Node2D] = []
	var tree := get_tree()
	if tree == null:
		return

	for node in tree.get_nodes_in_group("hiders"):
		if node is Node2D and node != get_parent():
			potential_targets.append(node)

	for node in tree.get_nodes_in_group("player"):
		if node is Node2D and node != get_parent() and not potential_targets.has(node):
			potential_targets.append(node)

	var newly_visible: Array[Node2D] = []
	debug_los_rays.clear()

	for candidate in potential_targets:
		var inspection := inspect_target_visibility(candidate)
		if inspection["is_visible"]:
			newly_visible.append(candidate)
			if not visible_targets.has(candidate):
				target_spotted.emit(candidate)
		debug_los_rays.append(inspection)

	for prev in visible_targets:
		if not newly_visible.has(prev):
			target_lost.emit(prev)

	visible_targets = newly_visible

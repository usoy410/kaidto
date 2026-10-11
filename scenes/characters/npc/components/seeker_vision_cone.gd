class_name SeekerVisionCone
extends Node2D

## 2D Field-of-View (FOV) and Line-of-Sight (LoS) Vision Cone for Project Kaidto.
##
## Attached to Seeker / Taya AI (and future Barangay Tanod patrols) to detect hiders.
## Casts dynamic physics rays against world collision geometry (tree trunks, house walls, rocks)
## and respects HidingBush concealment flags to deliver authentic stealth gameplay.

## Emitted when a new hider or player is spotted entering the vision cone.
signal target_spotted(target: Node2D)

## Emitted when a previously spotted hider leaves the vision cone or becomes concealed.
signal target_lost(target: Node2D)

@export_group("Vision Parameters")
## Total field-of-view angle in degrees.
@export_range(30.0, 180.0) var fov_angle_deg: float = 85.0

## Maximum sight distance in pixels.
@export var view_distance: float = 220.0

## Physics collision mask to check for LoS occlusion (defaults to world obstacles on Layer 1).
@export_flags_2d_physics var collision_mask: int = 1

## Scan frequency in seconds (interval between raycast sweeps for performance).
@export var scan_interval: float = 0.1

@export_group("Visualization")
## Whether to render the subtle ambient vision cone mesh on screen.
@export var show_visual_cone: bool = true:
	set(value):
		show_visual_cone = value
		queue_redraw()

## Color and alpha applied to the visual vision cone.
@export var cone_color: Color = Color(1.0, 0.94, 0.75, 0.14)

## Outline border color of the vision cone.
@export var cone_outline_color: Color = Color(1.0, 0.92, 0.65, 0.35)

## Reference to child Flashlight PointLight2D node.
@onready var flashlight: PointLight2D = get_node_or_null("Flashlight")

## Currently facing angle in radians.
var facing_angle: float = 0.0:
	set(value):
		facing_angle = value
		if flashlight == null:
			flashlight = get_node_or_null("Flashlight")
		if flashlight != null:
			flashlight.rotation = facing_angle
		queue_redraw()

## List of targets currently visible within the vision cone.
var visible_targets: Array[Node2D] = []

## Timer tracking scan intervals.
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


func _draw() -> void:
	if not show_visual_cone or view_distance <= 0.0:
		return

	# Generate 2D arc polygon representing the vision cone
	var half_fov := deg_to_rad(fov_angle_deg * 0.5)
	var start_angle := facing_angle - half_fov
	var end_angle := facing_angle + half_fov
	var segments := 18

	var points := PackedVector2Array()
	points.append(Vector2.ZERO)

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var angle := lerp_angle(start_angle, end_angle, t)
		points.append(Vector2(cos(angle), sin(angle)) * view_distance)

	# Draw filled soft cone and perimeter outline
	if points.size() >= 3:
		draw_colored_polygon(points, cone_color)
		for i in range(1, points.size()):
			draw_line(points[i - 1], points[i], cone_outline_color, 1.0)
		draw_line(points[points.size() - 1], Vector2.ZERO, cone_outline_color, 1.0)


## Aligns the vision cone to a Direction8 facing direction.
func align_to_direction(direction: Direction8.FacingDirection) -> void:
	facing_angle = Direction8.to_angle(direction)


## Aligns the vision cone towards a 2D aim vector.
func align_to_vector(direction_vector: Vector2) -> void:
	if direction_vector != Vector2.ZERO:
		facing_angle = direction_vector.angle()


## Evaluates whether a target is visible given FOV angle, distance, occlusion, and concealment.
func can_see_target(target: Node2D) -> bool:
	if target == null:
		return false

	# 1. Check bush concealment flag on the target
	if "is_hidden" in target and target.is_hidden:
		return false

	# 2. Check distance
	var target_pos := target.global_position if (target.global_position != Vector2.ZERO or target.position == Vector2.ZERO) else target.position
	var source_pos := global_position if (global_position != Vector2.ZERO or position == Vector2.ZERO) else position
	var to_target := target_pos - source_pos
	var dist_sq := to_target.length_squared()
	if dist_sq > (view_distance * view_distance) or dist_sq <= 1.0:
		return false

	# 3. Check FOV angle
	var target_angle := to_target.angle()
	var angle_diff := absf(wrapf(target_angle - facing_angle, -PI, PI))
	var half_fov := deg_to_rad(fov_angle_deg * 0.5)
	if angle_diff > half_fov:
		return false

	# 4. Check physics raycast for wall/trunk/rock occlusion
	if not is_inside_tree():
		return true

	var space_state := get_world_2d().direct_space_state
	if space_state == null:
		return true

	var query := PhysicsRayQueryParameters2D.create(source_pos, target_pos, collision_mask)
	# Exclude self and target from blocking the ray
	var owner_node := get_parent()
	var exclude_rids: Array[RID] = []
	if owner_node is CollisionObject2D:
		exclude_rids.append(owner_node.get_rid())
	if target is CollisionObject2D:
		exclude_rids.append(target.get_rid())
	query.exclude = exclude_rids

	var result := space_state.intersect_ray(query)
	# If ray hit nothing before reaching target, target is in clear line-of-sight
	return result.is_empty()


## Scans all potential targets in the scene tree belonging to 'hiders' or 'players' groups.
func _scan_registered_targets() -> void:
	var potential_targets: Array[Node2D] = []
	var tree := get_tree()
	if tree == null:
		return

	# Gather potential hiders from standard groups
	for node in tree.get_nodes_in_group("hiders"):
		if node is Node2D and node != get_parent():
			potential_targets.append(node)

	for node in tree.get_nodes_in_group("player"):
		if node is Node2D and node != get_parent() and not potential_targets.has(node):
			potential_targets.append(node)

	# Evaluate visibility for each candidate
	var newly_visible: Array[Node2D] = []
	for candidate in potential_targets:
		if can_see_target(candidate):
			newly_visible.append(candidate)
			if not visible_targets.has(candidate):
				target_spotted.emit(candidate)

	# Check for lost targets
	for prev in visible_targets:
		if not newly_visible.has(prev):
			target_lost.emit(prev)

	visible_targets = newly_visible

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
@export var show_visual_cone: bool = false:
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
		ShadowCompatibility.apply(flashlight,true)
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
	SeekerConeDrawing.draw(self)

## Aligns the vision cone to a Direction8 facing direction.
func align_to_direction(direction: Direction8.FacingDirection) -> void:
	facing_angle = Direction8.to_angle(direction)

## Aligns the vision cone towards a 2D aim vector.
func align_to_vector(direction_vector: Vector2) -> void:
	if direction_vector != Vector2.ZERO:
		facing_angle = direction_vector.angle()

## Evaluates target visibility and returns detailed diagnostics for steering and debug visualization.
func inspect_target_visibility(target: Node2D) -> Dictionary:
	return SeekerTargetSight.inspect(self, target)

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

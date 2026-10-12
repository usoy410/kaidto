class_name FootstepIndicatorOverlay
extends Control

## Fullscreen screen-space indicator overlay for directional sound cues (Call of Duty style).
##
## Rules:
## 1. Strictly active ONLY when Tagu-taguan match is in progress (COUNTING or SEEKING).
## 2. When an out-of-sight character moves, displays a directional acoustic sound cue in screen.
## 3. Direction points to the world location where the footstep noise occurred (NOT following the character).
## 4. Smoothly fades out over duration, clearing immediately when Taguan concludes.

const FootstepTexture: Texture2D = preload("res://assets/sprites/effects/footstep.png")

var player_node: Node2D = null
var _indicators: Array[Dictionary] = []

@export var indicator_radius_ratio: float = 0.38
@export var indicator_lifetime: float = 0.95


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group("footstep_indicator_overlays")
	_resolve_player()


func _resolve_player() -> void:
	if is_inside_tree() and get_tree() != null:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node2D:
			player_node = players[0] as Node2D
			return

	var p: Node = get_parent()
	while p != null:
		for child in p.get_children():
			if child.is_in_group("player") and child is Node2D:
				player_node = child as Node2D
				return
		p = p.get_parent()


## Triggers a screen sound cue pointing toward source_pos.
func trigger_footstep_cue(source_pos: Vector2, source_character: Node2D = null) -> void:
	if not _is_taguan_active():
		return

	if player_node == null or not is_instance_valid(player_node):
		_resolve_player()
	if player_node == null:
		return

	# Never trigger indicator for the player's own footsteps
	if source_character == player_node:
		return

	# Only show if target is NOT in player's direct view
	if source_character != null and is_instance_valid(source_character):
		if _can_player_see_target(player_node, source_character):
			return

	# Call of Duty style: record the footstep event location (does NOT follow character)
	_indicators.append({
		"source_pos": source_pos,
		"time_left": indicator_lifetime,
		"max_time": indicator_lifetime,
	})
	queue_redraw()


func _process(delta: float) -> void:
	if not _is_taguan_active():
		if not _indicators.is_empty():
			_indicators.clear()
			queue_redraw()
		return

	if _indicators.is_empty():
		return

	var active_indices: Array[int] = []
	for i in range(_indicators.size()):
		var ind: Dictionary = _indicators[i]
		ind["time_left"] -= delta
		if ind["time_left"] > 0.0:
			active_indices.append(i)

	if active_indices.size() != _indicators.size():
		var remaining: Array[Dictionary] = []
		for idx in active_indices:
			remaining.append(_indicators[idx])
		_indicators = remaining

	queue_redraw()


func _draw() -> void:
	if _indicators.is_empty() or FootstepTexture == null or not _is_taguan_active():
		return

	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0 or vp_size.y <= 0:
		return

	var center := vp_size * 0.5
	if player_node != null and is_instance_valid(player_node):
		var canvas_xform := player_node.get_global_transform_with_canvas()
		center = canvas_xform.origin

	var base_radius: float = minf(vp_size.x, vp_size.y) * indicator_radius_ratio
	var player_pos: Vector2 = player_node.global_position if player_node != null and is_instance_valid(player_node) else Vector2.ZERO

	for ind in _indicators:
		# Static sound origin: points directly to where the step occurred
		var sound_pos: Vector2 = ind["source_pos"]
		var dir := sound_pos - player_pos
		if dir.length_squared() < 1.0:
			continue
		var angle := dir.angle()

		var alpha: float = clampf(ind["time_left"] / ind["max_time"], 0.0, 1.0)
		var cue_center := center + Vector2(cos(angle), sin(angle)) * (base_radius - 6.0)

		# 1. Primary Call of Duty acoustic sound wave arc
		var primary_col := Color(1.0, 0.38, 0.12, alpha * 0.85)
		draw_arc(center, base_radius, angle - 0.30, angle + 0.30, 14, primary_col, 3.5)

		# 2. Outer acoustic ripple pulse wave
		var ripple_col := Color(1.0, 0.65, 0.22, alpha * 0.45)
		draw_arc(center, base_radius + 6.0, angle - 0.20, angle + 0.20, 10, ripple_col, 1.8)

		# 3. Directional footstep icon oriented along sound vector
		var icon_size := Vector2(24.0, 24.0)
		var rect := Rect2(-icon_size * 0.5, icon_size)
		draw_set_transform(cue_center, angle + PI * 0.5, Vector2.ONE)
		draw_texture_rect(FootstepTexture, rect, false, Color(1.0, 0.90, 0.55, alpha * 0.95))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _is_taguan_active() -> bool:
	return FootstepSpawner.is_taguan_match_active(self)


func _can_player_see_target(player: Node2D, target: Node2D) -> bool:
	return FootstepSpawner.can_player_see_target(player, target)

class_name VignetteOverlay
extends ColorRect

## Fullscreen vignette overlay controller for Project Kaidto.
##
## Tracks player screen-space coordinates and feeds uniforms to vignette.gdshader
## to create an authentic peripheral darkness ring around the player character.
##
## Per Tagu-taguan design rules:
## Vignette is inactive (opacity = 0.0) during normal exploration.
## When the player is the Seeker in Taguan, it transitions open after the countdown!

@export var inner_radius: float = 0.28:
	set(val):
		inner_radius = val
		_update_material()

@export var outer_radius: float = 0.48:
	set(val):
		outer_radius = val
		_update_material()

@export var vignette_color: Color = Color(0.0, 0.0, 0.0, 1.0):
	set(val):
		vignette_color = val
		_update_material()

@export var vignette_opacity: float = 0.0:
	set(val):
		vignette_opacity = val
		_update_material()

var player_node: Node2D = null
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0
	_resolve_player()
	_update_material()


func _process(_delta: float) -> void:
	if vignette_opacity <= 0.0:
		return
	if player_node == null or not is_instance_valid(player_node):
		_resolve_player()
	_update_player_screen_position()


## Smoothly fades the vignette in or out.
func set_active(active: bool, duration: float = 1.0) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var target_opacity := 1.0 if active else 0.0
	if duration <= 0.0:
		vignette_opacity = target_opacity
		return

	_tween = create_tween()
	_tween.tween_property(self, "vignette_opacity", target_opacity, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _resolve_player() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var players := tree.get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node2D:
		player_node = players[0]


func _update_player_screen_position() -> void:
	var vp := get_viewport()
	if vp == null or material == null:
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size.y <= 0.0:
		return
	var aspect := vp_size.x / vp_size.y
	(material as ShaderMaterial).set_shader_parameter("aspect_ratio", aspect)

	var screen_pos := Vector2(0.5, 0.5)
	if player_node != null and is_instance_valid(player_node):
		var canvas_xform := player_node.get_global_transform_with_canvas()
		var p_pos := canvas_xform.origin
		screen_pos = Vector2(p_pos.x / vp_size.x, p_pos.y / vp_size.y)

	(material as ShaderMaterial).set_shader_parameter("player_screen_pos", screen_pos)


func _update_material() -> void:
	if material is ShaderMaterial:
		var sm := material as ShaderMaterial
		sm.set_shader_parameter("inner_radius", inner_radius)
		sm.set_shader_parameter("outer_radius", outer_radius)
		sm.set_shader_parameter("vignette_color", vignette_color)
		sm.set_shader_parameter("vignette_opacity", vignette_opacity)

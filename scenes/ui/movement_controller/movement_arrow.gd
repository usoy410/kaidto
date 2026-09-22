class_name MovementArrow
extends TextureRect

## Directional arrow component for the mobile movement controller.
## Displays a rotated arrow sprite and handles highlight and tactile press feedback.
## Adheres to Global AI Skills animation guidelines (under 300ms, ease-out, transform-only).

## Cardinal direction represented by this arrow (e.g. Vector2.UP, Vector2.DOWN).
@export var direction: Vector2 = Vector2.UP

## Normal color tint for idle arrow state.
@export var normal_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)

## Brighter warm tint when active or highlighted by stick movement.
@export var active_modulate: Color = Color(1.35, 1.25, 0.95, 1.0)

## Whether this arrow is currently active (tapped or stick pointed towards it).
var is_active: bool = false:
	set(value):
		if is_active != value:
			is_active = value
			_update_visuals()

## Whether this arrow is physically pressed down by finger tap.
var is_pressed: bool = false:
	set(value):
		if is_pressed != value:
			is_pressed = value
			_update_visuals()

var _tween: Tween

func _ready() -> void:
	# Ensure pivot is centered for symmetric rotation and scale animations
	pivot_offset = size * 0.5
	modulate = normal_modulate


## Updates arrow highlight and tactile scale feedback.
func set_state(active: bool, pressed: bool = false) -> void:
	is_active = active
	is_pressed = pressed


## Triggers a quick tactile bounce animation when tapped directly.
func bounce() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2(0.94, 0.94), 0.08)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.12)


## Smoothly transitions modulate color and scale based on active/pressed state.
func _update_visuals() -> void:
	var target_modulate := active_modulate if (is_active or is_pressed) else normal_modulate
	var target_scale := Vector2(0.95, 0.95) if is_pressed else Vector2.ONE

	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate", target_modulate, 0.12)
	_tween.tween_property(self, "scale", target_scale, 0.12)

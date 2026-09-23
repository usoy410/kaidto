class_name ActionButton
extends TextureButton

## Reusable tactile action button component for Project Kaidto HUD.
## Provides responsive scale-down on press, elastic release bounce,
## active/inactive state tints, and animated action pops.

@export_group("Visual Feedback")
## Tint modulate when this button represents an active toggle (e.g. Flashlight ON, Sprint active).
@export var active_modulate: Color = Color(1.15, 1.15, 1.0, 1.0)

## Tint modulate when this button is in an inactive/restful state.
@export var inactive_modulate: Color = Color(0.85, 0.85, 0.85, 0.92)

## Whether this toggle button is currently in the active state.
var is_active: bool = false:
	set(value):
		is_active = value
		modulate = active_modulate if is_active else inactive_modulate

var _tween: Tween


func _ready() -> void:
	if not button_down.is_connected(_on_button_down):
		button_down.connect(_on_button_down)
	if not button_up.is_connected(_on_button_up):
		button_up.connect(_on_button_up)
	modulate = inactive_modulate


func _on_button_down() -> void:
	_animate_scale(Vector2(0.9, 0.9), 0.08, Tween.TRANS_BACK, Tween.EASE_OUT)


func _on_button_up() -> void:
	_animate_scale(Vector2(1.0, 1.0), 0.12, Tween.TRANS_BACK, Tween.EASE_OUT)


## Plays an energetic pop/bounce animation when an action or hotkey is triggered.
func bounce() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2(1.12, 1.12), 0.07).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate_scale(target_scale: Vector2, duration: float, trans: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", target_scale, duration).set_trans(trans).set_ease(ease_type)

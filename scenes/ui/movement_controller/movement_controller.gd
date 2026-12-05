class_name MovementController
extends Control

## Hybrid mobile movement controller combining an analog joystick and 4-way arrow D-pad.
## Features tactile arrow tapping, 360-degree analog stick dragging, and smooth spring-back.
## Adheres to Global AI Skills (Emil Kowalski) motion engineering principles.

signal movement_vector_changed(vector: Vector2)
signal arrow_pressed(direction: Vector2)
signal arrow_released(direction: Vector2)

@export_group("References")
@export var player: Player:
	set(value):
		player = value
		if _bridge != null: _bridge.player = player

@export_group("Control Settings")
@export var max_radius: float = 46.0
@export var deadzone: float = 8.0
@export var arrow_threshold_distance: float = 30.0
@export var simulate_input_actions: bool = true:
	set(value):
		simulate_input_actions = value
		if _bridge != null: _bridge.simulate_input_actions = value

## Current normalized 2D movement vector (-1.0 to 1.0).
var movement_vector: Vector2 = Vector2.ZERO:
	set(value):
		if not movement_vector.is_equal_approx(value):
			movement_vector = value
			movement_vector_changed.emit(movement_vector)
			if _bridge != null: _bridge.dispatch(movement_vector)

var _active_touch_id: int = -1
var _knob_tween: Tween
var _bridge: JoystickInputBridge

@onready var ring: TextureRect = $Ring
@onready var knob: TextureRect = $Knob
@onready var arrow_up: MovementArrow = $ArrowUp
@onready var arrow_right: MovementArrow = $ArrowRight
@onready var arrow_down: MovementArrow = $ArrowDown
@onready var arrow_left: MovementArrow = $ArrowLeft

func _ready() -> void:
	if player == null:
		player = JoystickInputBridge.find_player(self)
	_bridge = JoystickInputBridge.new(player, simulate_input_actions)
	_reset_knob_position(true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var touch_idx := (event as InputEventScreenTouch).index if event is InputEventScreenTouch else 0
		if event.is_pressed() and _active_touch_id == -1:
			_active_touch_id = touch_idx
			_handle_touch(event.position, true)
			accept_event()
		elif not event.is_pressed() and _active_touch_id == touch_idx:
			_active_touch_id = -1
			_release_touch()
			accept_event()

	elif (event is InputEventScreenDrag or event is InputEventMouseMotion) and _active_touch_id != -1:
		var drag_idx := (event as InputEventScreenDrag).index if event is InputEventScreenDrag else 0
		if drag_idx == _active_touch_id:
			_handle_touch(event.position, false)
			accept_event()


func _handle_touch(pos: Vector2, is_initial_tap: bool) -> void:
	var center := size * 0.5
	var offset := pos - center
	var dist := offset.length()
	var dir := offset.normalized() if dist > 0.001 else Vector2.ZERO

	if is_initial_tap and dist > (max_radius + 4.0):
		var cardinal := _get_cardinal_direction(dir)
		_trigger_arrow_tap(cardinal)
		return

	knob.position = center + offset.limit_length(max_radius) - knob.size * 0.5
	if dist < deadzone:
		movement_vector = Vector2.ZERO
		_update_arrow_highlights(Vector2.ZERO)
	else:
		var strength := clampf((dist - deadzone) / (max_radius - deadzone), 0.0, 1.0)
		movement_vector = dir * strength
		_update_arrow_highlights(dir if dist >= arrow_threshold_distance else Vector2.ZERO)


func _trigger_arrow_tap(cardinal: Vector2) -> void:
	movement_vector = cardinal
	knob.position = (size * 0.5) + (cardinal * max_radius * 0.75) - (knob.size * 0.5)
	var arrow := _get_arrow_for_direction(cardinal)
	if arrow != null:
		arrow.bounce()
		arrow.set_state(true, true)
	arrow_pressed.emit(cardinal)


## Drop a drag when a modal covers the pad and intercepts its release event.
func cancel_input() -> void:
	_active_touch_id = -1
	_release_touch()


func _release_touch() -> void:
	if movement_vector != Vector2.ZERO:
		arrow_released.emit(movement_vector)
	movement_vector = Vector2.ZERO
	if _bridge != null: _bridge.release_all()
	_update_arrow_highlights(Vector2.ZERO)
	_reset_knob_position(false)


func _reset_knob_position(immediate: bool) -> void:
	var rest_pos := (size * 0.5) - (knob.size * 0.5)
	if _knob_tween != null and _knob_tween.is_valid(): _knob_tween.kill()
	if immediate:
		knob.position = rest_pos
	else:
		_knob_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_knob_tween.tween_property(knob, "position", rest_pos, 0.15)


func _update_arrow_highlights(dir: Vector2) -> void:
	arrow_up.set_state(dir.y < -0.38, false)
	arrow_down.set_state(dir.y > 0.38, false)
	arrow_left.set_state(dir.x < -0.38, false)
	arrow_right.set_state(dir.x > 0.38, false)


func _get_cardinal_direction(dir: Vector2) -> Vector2:
	if absf(dir.x) > absf(dir.y):
		return Vector2.RIGHT if dir.x > 0.0 else Vector2.LEFT
	return Vector2.DOWN if dir.y > 0.0 else Vector2.UP


func _get_arrow_for_direction(cardinal: Vector2) -> MovementArrow:
	match cardinal:
		Vector2.UP: return arrow_up
		Vector2.RIGHT: return arrow_right
		Vector2.DOWN: return arrow_down
		Vector2.LEFT: return arrow_left
		_: return null

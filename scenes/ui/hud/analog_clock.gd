class_name AnalogClock
extends Control

## Analog Clock widget for Project Kaidto featuring a rotatable hand over a 24h Sun/Moon dial,
## cozy parchment time display, and interactive tap-to-transition day/night atmosphere switching.

## Base angle (in degrees) of the hand pointer in the clock_hand.png source sprite.
const HAND_REST_ANGLE_DEG: float = 103.5

## Emitted whenever the clock widget is tapped or clicked (analog dial or digital time UI).
signal tapped()
## Emitted specifically when the analog clock dial (left half) is tapped.
signal analog_time_tapped()
## Emitted specifically when the digital time parchment (right half) is tapped.
signal digital_time_tapped()

@export_group("Configuration")
## When true, uses 24-hour dial rotation matching the Sun (day/left) and Moon (night/right) artwork.
@export var use_24_hour_dial: bool = true

@export_group("Interaction")
## When enabled, tapping or clicking the clock widget transitions between day and night.
@export var click_enabled: bool = true

## Optional reference to the active DayNightCycle in the scene. Auto-discovered if unassigned.
@export var day_night_cycle: DayNightCycle:
	set(val):
		_unbind_cycle(day_night_cycle)
		day_night_cycle = val
		_bind_cycle(day_night_cycle)

@onready var clock_frame: TextureRect = %ClockFrame
@onready var clock_hand: TextureRect = %ClockHand
@onready var clock_label: Label = %ClockLabel
@onready var day_label: Label = %DayLabel
@onready var period_badge: Label = %PeriodBadge
var _bounce_tween: Tween
var _glow_tween: Tween
var _last_tap_time_msec: int = 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if click_enabled else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if click_enabled else Control.CURSOR_ARROW
	for child in find_children("*", "Control"):
		if child is Control and child != self:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pivot_offset == Vector2.ZERO:
		pivot_offset = custom_minimum_size * 0.5
	if day_night_cycle == null:
		day_night_cycle = NodeUtils.find_day_night_cycle(self)

func _gui_input(event: InputEvent) -> void:
	if not click_enabled:
		return
	var is_tap := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		is_tap = true
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		is_tap = true
		pos = event.position
	if is_tap:
		accept_event()
		_handle_tap(pos)

## Handles tap execution, debouncing, tactile bounce, and signal emission.
func _handle_tap(local_pos: Vector2) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_tap_time_msec < 350:
		return
	_last_tap_time_msec = now
	bounce()
	var w: float = size.x if size.x > 0.0 else custom_minimum_size.x
	if local_pos.x < w * 0.45:
		analog_time_tapped.emit()
	else:
		digital_time_tapped.emit()
	tapped.emit()
	if day_night_cycle != null:
		day_night_cycle.toggle_day_night()

## Public method allowing programmatic tap invocation.
func handle_tap(local_pos: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var sz := size if size != Vector2.ZERO else custom_minimum_size
	_handle_tap(local_pos if local_pos.x >= 0.0 else sz * 0.5)

## Plays a tactile squash and elastic spring pop animation on the clock widget.
func bounce() -> void:
	if _bounce_tween != null and _bounce_tween.is_valid():
		_bounce_tween.kill()
	_bounce_tween = create_tween()
	_bounce_tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.07).set_trans(Tween.TRANS_SINE)
	_bounce_tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Pulses a warm golden shimmer modulate during day/night transitions.
func pulse_glow(is_glowing: bool) -> void:
	if _glow_tween != null and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = create_tween()
	var col: Color = Color(1.15, 1.12, 1.04, 1.0) if is_glowing else Color.WHITE
	_glow_tween.tween_property(self, "modulate", col, 0.4).set_trans(Tween.TRANS_SINE)

func _bind_cycle(c: DayNightCycle) -> void:
	if c == null or not is_instance_valid(c): return
	if not c.transition_started.is_connected(_on_cycle_transition):
		c.transition_started.connect(_on_cycle_transition)
	if not c.transition_completed.is_connected(_on_cycle_completed):
		c.transition_completed.connect(_on_cycle_completed)

func _unbind_cycle(c: DayNightCycle) -> void:
	if c == null or not is_instance_valid(c): return
	if c.transition_started.is_connected(_on_cycle_transition):
		c.transition_started.disconnect(_on_cycle_transition)
	if c.transition_completed.is_connected(_on_cycle_completed):
		c.transition_completed.disconnect(_on_cycle_completed)

func _on_cycle_transition(_to_night: bool, _d: float) -> void:
	pulse_glow(true)

func _on_cycle_completed(_is_night: bool) -> void:
	pulse_glow(false)

## Rotates the analog clock hand to point at the current time.
func update_hand(hour: float) -> void:
	var hand := clock_hand if clock_hand != null else get_node_or_null("%ClockHand") as TextureRect
	if hand == null: return
	var target_deg: float = (fmod(hour, 24.0) / 24.0) * 360.0 if use_24_hour_dial else (fmod(hour, 12.0) / 12.0) * 360.0 - 90.0
	hand.rotation_degrees = target_deg - HAND_REST_ANGLE_DEG

## Updates time, day, and period badge labels.
func set_time_display(time_str: String, day_str: String, period_str: String, period_color: Color) -> void:
	var cl := clock_label if clock_label != null else get_node_or_null("%ClockLabel") as Label
	var dl := day_label if day_label != null else get_node_or_null("%DayLabel") as Label
	var pb := period_badge if period_badge != null else get_node_or_null("%PeriodBadge") as Label
	if cl != null: cl.text = time_str
	if dl != null: dl.text = day_str
	if pb != null:
		pb.text = period_str
		pb.modulate = period_color

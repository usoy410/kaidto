class_name DayNightHUD
extends CanvasLayer

## Cozy Barrio Life HUD coordinating the analog clock, day counter, period badge,
## and tactile hanging wooden notification banner for Project Kaidto.
##
## Subscribes to DayNightCycle signals and coordinates the slide-down wooden notification
## signboard suspended beneath the clock frame with rope ties.

const AnalogClockScript = preload("res://scenes/ui/hud/analog_clock.gd")

## Base angle (in degrees) of the hand pointer in the clock_hand.png source sprite.
const HAND_REST_ANGLE_DEG: float = AnalogClockScript.HAND_REST_ANGLE_DEG

## Vertical position of the notification popup when resting open below the clock frame.
## In clipper local coordinates, this perfectly aligns ropes and signboard with ideal reference.
const POPUP_REST_Y: float = -440.0

## Vertical position of the notification popup when retracted behind the clock frame.
## Fully concealed above the clipper top edge (y < 0 in clipper coordinates).
const POPUP_RETRACTED_Y: float = -900.0

## Duration of slide down transition in seconds.
const SLIDE_DOWN_DURATION: float = 0.65

## Duration of slide up transition in seconds.
const SLIDE_UP_DURATION: float = 0.45

## Default duration to display the notification before retracting.
const DEFAULT_DISPLAY_DURATION: float = 4.0

@export_group("References")
## Reference to the active DayNightCycle in the scene.
## If null, attempts to find one dynamically at runtime.
@export var day_night_cycle: DayNightCycle

@export_group("Configuration")
## When enabled, keys T (advance 1h), C (jump to 17:55 curfew eve), N (jump to night),
## and P (pause/resume) can be used for rapid feature testing during development.
@export var enable_debug_keys: bool = true

@onready var analog_clock: Control = %AnalogClock
@onready var notification_clipper: Control = %NotificationClipper
@onready var notification_popup: Control = %NotificationPopup
@onready var notification_title: Label = %NotificationTitle
@onready var notification_subtitle: Label = %NotificationSubtitle
@onready var fast_forward_button: FastForwardButton = get_node_or_null("%FastForwardButton")

func _get_analog_clock() -> Control:
	if analog_clock == null:
		analog_clock = get_node_or_null("%AnalogClock")
	return analog_clock

func _get_notification_clipper() -> Control:
	if notification_clipper == null:
		notification_clipper = get_node_or_null("%NotificationClipper")
	return notification_clipper

func _get_notification_popup() -> Control:
	if notification_popup == null:
		notification_popup = get_node_or_null("%NotificationPopup")
	return notification_popup

func _get_notification_title() -> Label:
	if notification_title == null:
		notification_title = get_node_or_null("%NotificationTitle")
	return notification_title

func _get_notification_subtitle() -> Label:
	if notification_subtitle == null:
		notification_subtitle = get_node_or_null("%NotificationSubtitle")
	return notification_subtitle

## Compatibility accessors for legacy banner and label references
var curfew_banner: Control:
	get:
		return _get_notification_popup()
var curfew_title: Label:
	get:
		return _get_notification_title()
var curfew_subtitle: Label:
	get:
		return _get_notification_subtitle()

## Compatibility accessors for existing tests and external references
var clock_hand: TextureRect:
	get:
		var ac = _get_analog_clock()
		return ac.clock_hand if ac != null else get_node_or_null("%ClockHand")
	set(val):
		var ac = _get_analog_clock()
		if ac != null:
			ac.clock_hand = val

var clock_label: Label:
	get:
		var ac = _get_analog_clock()
		return ac.clock_label if ac != null else get_node_or_null("%ClockLabel")

var day_label: Label:
	get:
		var ac = _get_analog_clock()
		return ac.day_label if ac != null else get_node_or_null("%DayLabel")

var period_badge: Label:
	get:
		var ac = _get_analog_clock()
		return ac.period_badge if ac != null else get_node_or_null("%PeriodBadge")

var _banner_tween: Tween

func _ready() -> void:
	if day_night_cycle == null:
		day_night_cycle = _find_day_night_cycle()
	
	if day_night_cycle != null:
		day_night_cycle.time_tick.connect(_on_time_tick)
		day_night_cycle.hour_tick.connect(_on_hour_tick)
		day_night_cycle.period_changed.connect(_on_period_changed)
		day_night_cycle.curfew_started.connect(_on_curfew_started)
		day_night_cycle.curfew_ended.connect(_on_curfew_ended)
		_refresh_display()
	
	if notification_popup != null:
		notification_popup.position.y = POPUP_RETRACTED_Y
	if notification_clipper != null:
		notification_clipper.visible = false

func _process(_delta: float) -> void:
	var ac = _get_analog_clock()
	if day_night_cycle != null and ac != null:
		ac.update_hand(day_night_cycle.current_hour)
		var current_time_str := day_night_cycle.get_time_string_12h()
		if clock_label != null and clock_label.text != current_time_str:
			_refresh_display()

func _unhandled_input(event: InputEvent) -> void:
	if not enable_debug_keys or day_night_cycle == null or not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	
	match key_event.keycode:
		KEY_T:
			day_night_cycle.set_time(day_night_cycle.current_hour + 1.0)
		KEY_C:
			day_night_cycle.set_time(17.916) # Jump to 17:55 (5m before Angelus curfew)
		KEY_N:
			day_night_cycle.set_time(21.0) # Jump to 21:00 (full night Tanod patrol hours)
		KEY_P:
			day_night_cycle.is_paused = not day_night_cycle.is_paused
		KEY_4:
			day_night_cycle.toggle_fast_forward()
			if fast_forward_button != null:
				fast_forward_button.bounce()


## Dynamically locates the DayNightCycle instance in the current tree if not explicitly assigned.
func _find_day_night_cycle() -> DayNightCycle:
	var tree := get_tree()
	if tree != null:
		var found = tree.get_first_node_in_group("day_night_cycle")
		if found is DayNightCycle:
			return found
	
	var parent_node := get_parent()
	if parent_node != null:
		var sibling = parent_node.get_node_or_null("DayNightCycle")
		if sibling is DayNightCycle:
			return sibling
	
	if tree != null and tree.current_scene != null:
		for child in tree.current_scene.get_children():
			if child is DayNightCycle:
				return child
	return null

## Refreshes clock, day, and period display using DayNightCycle state.
func _refresh_display() -> void:
	var ac = _get_analog_clock()
	if day_night_cycle == null or ac == null:
		return
	var d: int = day_night_cycle.current_day
	var weekday: String = day_night_cycle.get_weekday_tagalog(d)
	var day_str: String = "Araw %d • %s" % [d, weekday]
	var time_str: String = day_night_cycle.get_time_string_12h()
	var period: DayNightCycle.TimePeriod = day_night_cycle.current_period
	var icon_str: String = day_night_cycle.get_period_icon(period)
	var name_str: String = day_night_cycle.get_period_tagalog_name(period)
	var period_str: String = "%s %s" % [icon_str, name_str]
	var period_color: Color = _get_period_color(period)
	
	ac.set_time_display(time_str, day_str, period_str, period_color)
	ac.update_hand(day_night_cycle.current_hour)

## Backwards-compatible helper to rotate the clock hand.
func _update_clock_hand(hour: float) -> void:
	var ac = _get_analog_clock()
	if ac != null:
		ac.update_hand(hour)

func _on_time_tick(_day: int, _hour: int, _minute: int) -> void:
	_refresh_display()

func _on_hour_tick(_day: int, _hour: int) -> void:
	_refresh_display()

func _on_period_changed(_new_period: DayNightCycle.TimePeriod, _period_name: String) -> void:
	_refresh_display()

func _get_period_color(period: DayNightCycle.TimePeriod) -> Color:
	match period:
		DayNightCycle.TimePeriod.DAPIT_HAPON:
			return Color(0.78, 0.35, 0.08) # Warm sunset terracotta
		DayNightCycle.TimePeriod.ANGELUS_CURFEW:
			return Color(0.82, 0.12, 0.12) # Urgent curfew crimson
		DayNightCycle.TimePeriod.NIGHT, DayNightCycle.TimePeriod.DUSK:
			return Color(0.18, 0.28, 0.55) # Deep night indigo
		_:
			return Color(0.36, 0.24, 0.12) # Warm sepia earth

## Displays the concise Curfew Alert hanging notification signboard beneath the clock frame.
func _on_curfew_started() -> void:
	show_notification("Curfew Alert")

## Displays the Curfew Lifted notification signboard when dawn breaks.
func _on_curfew_ended() -> void:
	show_notification("Curfew Lifted")

## Displays a hanging wooden signboard that slides down from under the clock frame.
##
## Uses clip_contents and layered z-ordering so the ropes and signboard emerge
## seamlessly from behind the wooden clock frame, matching the ideal notification reference.
##
## [param title]: Primary heading shown in clean retro font on the wooden plaque.
## [param subtitle]: Optional secondary subtitle line; hidden when empty.
## [param hold_seconds]: Duration in seconds the notification stays open before sliding back up.
func show_notification(title: String, subtitle: String = "", hold_seconds: float = DEFAULT_DISPLAY_DURATION) -> void:
	var clipper = _get_notification_clipper()
	var popup = _get_notification_popup()
	var title_node = _get_notification_title()
	var sub_node = _get_notification_subtitle()
	if clipper == null or popup == null or title_node == null:
		return
	
	title_node.text = title
	if subtitle != "":
		if sub_node != null:
			sub_node.text = subtitle
			sub_node.visible = true
	else:
		if sub_node != null:
			sub_node.text = ""
			sub_node.visible = false
	
	clipper.visible = true
	
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	
	_banner_tween = create_tween()
	# Slide down from behind clock frame with authentic hanging sign bounce
	_banner_tween.tween_property(popup, "position:y", POPUP_REST_Y, SLIDE_DOWN_DURATION)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Hold open for player reading
	_banner_tween.tween_interval(hold_seconds)
	# Slide back up behind clock frame
	_banner_tween.tween_property(popup, "position:y", POPUP_RETRACTED_Y, SLIDE_UP_DURATION)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# Hide clipper once fully concealed
	_banner_tween.tween_callback(func() -> void:
		if clipper != null:
			clipper.visible = false
	)

## Legacy helper method for backward compatibility.
func _show_banner() -> void:
	show_notification(notification_title.text if notification_title != null else "Curfew Alert")

class_name DayNightHUD
extends CanvasLayer

## Cozy Barrio Life HUD coordinating the analog clock, day counter, period badge,
## and tactile hanging wooden notification banner for Project Kaidto.

const AnalogClockScript = preload("res://scenes/ui/hud/analog_clock.gd")
const HAND_REST_ANGLE_DEG: float = AnalogClockScript.HAND_REST_ANGLE_DEG
const DEFAULT_DISPLAY_DURATION: float = 4.0
const POPUP_REST_Y: float = -440.0
const POPUP_RETRACTED_Y: float = -900.0
const SLIDE_DOWN_DURATION: float = 0.65
const SLIDE_UP_DURATION: float = 0.45

@export_group("References")
## Reference to the active DayNightCycle in the scene. Auto-detected via NodeUtils if unassigned.
@export var day_night_cycle: DayNightCycle

@export_group("Configuration")
## When enabled, keys T (advance 1h), C (jump to curfew), N (toggle day/night), P (pause), and 4 (speed) test features.
@export var enable_debug_keys: bool = true

@onready var analog_clock: Control = %AnalogClock
@onready var notification_clipper: NotificationPopup = %NotificationClipper as NotificationPopup
@onready var notification_popup: Control = %NotificationPopup
@onready var notification_title: Label = %NotificationTitle
@onready var notification_subtitle: Label = %NotificationSubtitle
@onready var fast_forward_button: FastForwardButton = get_node_or_null("%FastForwardButton")
var _vignette_overlay_override: VignetteOverlay
@onready var vignette_overlay: VignetteOverlay:
	get: return _vignette_overlay_override if _vignette_overlay_override != null else get_node_or_null("%VignetteOverlay") as VignetteOverlay
	set(val): _vignette_overlay_override = val

var _footstep_overlay_override: Control
@onready var footstep_indicator_overlay: Control:
	get: return _footstep_overlay_override if _footstep_overlay_override != null else get_node_or_null("%FootstepIndicatorOverlay") as Control
	set(val): _footstep_overlay_override = val

## Backward compatibility accessors for tests and external scripts
var curfew_banner: Control:
	get: return notification_popup if notification_popup != null else get_node_or_null("%NotificationPopup") as Control
var curfew_title: Label:
	get: return notification_title if notification_title != null else get_node_or_null("%NotificationTitle") as Label
var curfew_subtitle: Label:
	get: return notification_subtitle if notification_subtitle != null else get_node_or_null("%NotificationSubtitle") as Label

var _clock_hand_override: TextureRect

func _get_analog_clock() -> Control:
	return analog_clock if analog_clock != null else get_node_or_null("%AnalogClock")

var clock_hand: TextureRect:
	get:
		if _clock_hand_override != null: return _clock_hand_override
		var ac := _get_analog_clock()
		return ac.clock_hand if (ac != null and ac.clock_hand != null) else get_node_or_null("%ClockHand") as TextureRect
	set(val):
		_clock_hand_override = val
		var ac := _get_analog_clock()
		if ac != null: ac.clock_hand = val

var clock_label: Label:
	get: var ac := _get_analog_clock(); return ac.clock_label if ac != null else get_node_or_null("%ClockLabel") as Label
var day_label: Label:
	get: var ac := _get_analog_clock(); return ac.day_label if ac != null else get_node_or_null("%DayLabel") as Label
var period_badge: Label:
	get: var ac := _get_analog_clock(); return ac.period_badge if ac != null else get_node_or_null("%PeriodBadge") as Label

func _ready() -> void:
	add_to_group("hud")
	if day_night_cycle == null:
		day_night_cycle = NodeUtils.find_day_night_cycle(self)
	if analog_clock != null:
		if analog_clock is AnalogClock: (analog_clock as AnalogClock).day_night_cycle = day_night_cycle
		if analog_clock.has_signal("tapped") and not analog_clock.tapped.is_connected(_on_clock_tapped):
			analog_clock.tapped.connect(_on_clock_tapped)
	if day_night_cycle != null:
		day_night_cycle.time_tick.connect(func(_d: int, _h: int, _m: int) -> void: _refresh_display())
		day_night_cycle.hour_tick.connect(func(_d: int, _h: int) -> void: _refresh_display())
		day_night_cycle.period_changed.connect(func(_p: DayNightCycle.TimePeriod, _name: String) -> void: _refresh_display())
		day_night_cycle.curfew_warning.connect(_on_curfew_warning)
		day_night_cycle.curfew_started.connect(_on_curfew_started)
		day_night_cycle.curfew_ended.connect(_on_curfew_ended)
		_refresh_display()

func _process(_delta: float) -> void:
	if day_night_cycle != null and analog_clock != null:
		analog_clock.update_hand(day_night_cycle.current_hour)

func _unhandled_input(event: InputEvent) -> void:
	if not enable_debug_keys or day_night_cycle == null or not (event is InputEventKey): return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo: return
	match key_event.keycode:
		KEY_T: day_night_cycle.set_time(day_night_cycle.current_hour + 1.0)
		KEY_C: day_night_cycle.set_time(day_night_cycle.curfew_hour - 5.0 / 60.0) # Five minutes before enforcement
		KEY_N: toggle_day_night()               # Smooth transition between day and night
		KEY_P: day_night_cycle.is_paused = not day_night_cycle.is_paused
		KEY_4:
			day_night_cycle.toggle_fast_forward()
			if fast_forward_button != null: fast_forward_button.bounce()

## Toggles smooth transition between day and night on the DayNightCycle.
func toggle_day_night() -> void:
	if day_night_cycle != null: day_night_cycle.toggle_day_night()

func _on_clock_tapped() -> void:
	if analog_clock is AnalogClock and (analog_clock as AnalogClock).day_night_cycle != null:
		return
	toggle_day_night()

## Refreshes clock, day, and period display using DayNightCycle state.
func _refresh_display() -> void:
	if day_night_cycle == null or analog_clock == null: return
	var d := day_night_cycle.current_day
	var day_str := "Araw %d • %s" % [d, day_night_cycle.get_weekday_tagalog(d)]
	var time_str := day_night_cycle.get_time_string_12h()
	var period := day_night_cycle.current_period
	var period_str := "%s %s" % [day_night_cycle.get_period_icon(period), day_night_cycle.get_period_tagalog_name(period)]
	analog_clock.set_time_display(time_str, day_str, period_str, _get_period_color(period))
	analog_clock.update_hand(day_night_cycle.current_hour)

func _update_clock_hand(hour: float) -> void:
	var ac := _get_analog_clock()
	if ac != null:
		if _clock_hand_override != null: ac.clock_hand = _clock_hand_override
		ac.update_hand(hour)
	elif clock_hand != null:
		var target_deg: float = (fmod(hour, 24.0) / 24.0) * 360.0
		clock_hand.rotation_degrees = target_deg - HAND_REST_ANGLE_DEG

func _get_period_color(period: DayNightCycle.TimePeriod) -> Color:
	match period:
		DayNightCycle.TimePeriod.DAPIT_HAPON: return Color(0.78, 0.35, 0.08)
		DayNightCycle.TimePeriod.ANGELUS: return Color(0.82, 0.42, 0.16)
		DayNightCycle.TimePeriod.NIGHT, DayNightCycle.TimePeriod.DUSK: return Color(0.18, 0.28, 0.55)
		_: return Color(0.36, 0.24, 0.12)

func _on_curfew_warning() -> void:
	show_notification("Malapit na ang curfew", "30 minuto na lang. Maghanda nang umuwi.", 6.0)

func _on_curfew_started() -> void:
	show_notification("Curfew na!", "Oras nang umuwi. Nagpapatrolya na ang Tanod.", 6.0)
func _on_curfew_ended() -> void: show_notification("Curfew Lifted")

## Displays the hanging wooden notification signboard beneath the clock frame.
func show_notification(title: String, subtitle: String = "", hold_seconds: float = DEFAULT_DISPLAY_DURATION) -> void:
	var clipper := notification_clipper if notification_clipper != null else get_node_or_null("%NotificationClipper") as NotificationPopup
	if clipper != null: clipper.display(title, subtitle, hold_seconds)

func _show_banner() -> void:
	var title_lbl := notification_title if notification_title != null else get_node_or_null("%NotificationTitle") as Label
	show_notification(title_lbl.text if title_lbl != null else "Curfew Alert")

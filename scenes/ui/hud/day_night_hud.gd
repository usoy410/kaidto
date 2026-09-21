class_name DayNightHUD
extends CanvasLayer

## Cozy Barrio Life HUD coordinating the analog clock, day counter, period badge,
## and Angelus / Curfew alert banner for Project Kaidto.
##
## Subscribes to DayNightCycle signals and provides developer hotkeys for rapid time testing.

const AnalogClockScript = preload("res://scenes/ui/hud/analog_clock.gd")

## Base angle (in degrees) of the hand pointer in the clock_hand.png source sprite.
const HAND_REST_ANGLE_DEG: float = AnalogClockScript.HAND_REST_ANGLE_DEG

@export_group("References")
## Reference to the active DayNightCycle in the scene.
## If null, attempts to find one dynamically at runtime.
@export var day_night_cycle: DayNightCycle

@export_group("Configuration")
## When enabled, keys T (advance 1h), C (jump to 17:55 curfew eve), N (jump to night),
## and P (pause/resume) can be used for rapid feature testing during development.
@export var enable_debug_keys: bool = true

@onready var analog_clock: Control = %AnalogClock
@onready var curfew_banner: PanelContainer = %CurfewBanner
@onready var curfew_title: Label = %CurfewTitle
@onready var curfew_subtitle: Label = %CurfewSubtitle

func _get_analog_clock() -> Control:
	if analog_clock == null:
		analog_clock = get_node_or_null("%AnalogClock")
	return analog_clock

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
	
	curfew_banner.modulate.a = 0.0
	curfew_banner.visible = false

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

## Shows the dramatic Angelus / Curfew warning toast banner.
func _on_curfew_started() -> void:
	curfew_title.text = "🔔 6:00 PM — ORASYON!"
	curfew_subtitle.text = "Tumunog na ang kampana! Umuwi na sa bahay bago mag-curfew."
	_show_banner()

func _on_curfew_ended() -> void:
	curfew_title.text = "🌅 5:00 AM — BUKANG-LIWAYWAY"
	curfew_subtitle.text = "Tapos na ang curfew. Ligtas nang lumabas sa barangay."
	_show_banner()

func _show_banner() -> void:
	curfew_banner.visible = true
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	
	_banner_tween = create_tween()
	_banner_tween.tween_property(curfew_banner, "modulate:a", 1.0, 0.5)
	_banner_tween.tween_interval(4.0)
	_banner_tween.tween_property(curfew_banner, "modulate:a", 0.0, 0.8)
	_banner_tween.tween_callback(func() -> void: curfew_banner.visible = false)

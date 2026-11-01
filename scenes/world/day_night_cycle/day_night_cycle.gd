class_name DayNightCycle
extends CanvasModulate

## Day & Night cycle and curfew scheduler for Project Kaidto.
##
## Coordinates time advancement, 24-hour Philippine lighting palette, and curfew rules
## through specialized sub-components (<150 lines):
## - AtmosphereModulator: Calibrated lighting keyframes and ambient color math.
## - CurfewDirector: Barrio time periods, independent evening curfew, and night state evaluation.
## - DayNightTimeKeeper: Time progression, day rollover, clock ticks, and fast-forward mode.
## - DayNightTransitionController: Smooth tween animations for day/night time-lapse transitions.

const AtmosphereModulator = preload("res://scenes/world/day_night_cycle/components/atmosphere_modulator.gd")
const CurfewDirector = preload("res://scenes/world/day_night_cycle/components/curfew_director.gd")
const DayNightTimeKeeper = preload("res://scenes/world/day_night_cycle/components/day_night_time_keeper.gd")
const DayNightTransitionController = preload("res://scenes/world/day_night_cycle/components/day_night_transition_controller.gd")

## Re-export cultural period enum and calibrated keyframes for backward compatibility
const TimePeriod = CurfewDirector.TimePeriod
const TIME_KEYFRAMES: Array[Dictionary] = AtmosphereModulator.TIME_KEYFRAMES

## Signals
signal time_tick(day: int, hour: int, minute: int)
signal hour_tick(day: int, hour: int)
signal day_tick(day: int)
signal period_changed(new_period: TimePeriod, period_name: String)
signal curfew_started()
signal curfew_warning()
signal curfew_ended()
signal night_started()
signal morning_started()
signal fast_forward_toggled(is_fast: bool)
signal time_multiplier_changed(new_multiplier: float)
signal transition_started(is_transitioning_to_night: bool, duration: float)
signal transition_step(current_hour: float, current_color: Color)
signal transition_completed(is_night: bool)

## Sub-components
var modulator: AtmosphereModulator = AtmosphereModulator.new()
var curfew_dir: CurfewDirector = CurfewDirector.new()
var time_keeper: DayNightTimeKeeper = DayNightTimeKeeper.new()
var transition_ctrl: DayNightTransitionController = DayNightTransitionController.new()

@export_group("Time Flow")
@export_range(0.0, 24.0, 0.1) var initial_hour: float = 13.0
@export_range(1, 365) var initial_day: int = 1

@export_range(0.01, 60.0, 0.01) var minutes_per_second: float:
	get: return time_keeper.minutes_per_second
	set(value): time_keeper.minutes_per_second = value

@export_range(0.1, 100.0, 0.1) var time_multiplier: float:
	get: return time_keeper.time_multiplier
	set(value): time_keeper.time_multiplier = value

@export_range(1.0, 20.0, 0.5) var fast_forward_multiplier: float:
	get: return time_keeper.fast_forward_multiplier
	set(value): time_keeper.fast_forward_multiplier = value

@export var is_paused: bool:
	get: return time_keeper.is_paused
	set(value): time_keeper.is_paused = value

@export var curfew_hour: float:
	get: return curfew_dir.curfew_hour
	set(value): curfew_dir.curfew_hour = value

@export var curfew_end_hour: float:
	get: return curfew_dir.curfew_end_hour
	set(value): curfew_dir.curfew_end_hour = value

@export_group("Transitions")
@export_range(0.1, 10.0, 0.1) var transition_duration: float:
	get: return transition_ctrl.transition_duration
	set(value): transition_ctrl.transition_duration = value

@export_range(0.0, 24.0, 0.1) var day_target_hour: float:
	get: return transition_ctrl.day_target_hour
	set(value): transition_ctrl.day_target_hour = value

@export_range(0.0, 24.0, 0.1) var night_target_hour: float:
	get: return transition_ctrl.night_target_hour
	set(value): transition_ctrl.night_target_hour = value

@export var transition_trans_type: Tween.TransitionType:
	get: return transition_ctrl.transition_trans_type
	set(value): transition_ctrl.transition_trans_type = value

@export var transition_ease_type: Tween.EaseType:
	get: return transition_ctrl.transition_ease_type
	set(value): transition_ctrl.transition_ease_type = value

@export_group("Visuals")
@export var custom_gradient: Gradient:
	get: return modulator.custom_gradient
	set(value): modulator.custom_gradient = value

## Optional ambient color override (e.g. pitch black for closing eyes during Taguan counting).
## If alpha > 0, overrides standard diurnal color calculation.
@export var ambient_color_override: Color = Color(0, 0, 0, 0):
	set(value):
		ambient_color_override = value
		_update_lighting()

var current_hour: float:
	get: return time_keeper.current_hour
	set(value): time_keeper.current_hour = value

var current_day: int:
	get: return time_keeper.current_day
	set(value): time_keeper.current_day = value

var current_period: TimePeriod:
	get: return curfew_dir.current_period
	set(value): curfew_dir.current_period = value

var is_curfew_active: bool:
	get: return curfew_dir.is_curfew_active
	set(value): curfew_dir.is_curfew_active = value

var is_fast_forward: bool:
	get: return time_keeper.is_fast_forward
	set(value): time_keeper.is_fast_forward = value

var is_transitioning: bool:
	get: return transition_ctrl.is_transitioning


func _init() -> void:
	time_keeper.time_tick.connect(func(d: int, h: int, m: int) -> void: time_tick.emit(d, h, m))
	time_keeper.hour_tick.connect(func(d: int, h: int) -> void: hour_tick.emit(d, h))
	time_keeper.day_tick.connect(func(d: int) -> void: day_tick.emit(d))
	time_keeper.fast_forward_toggled.connect(func(f: bool) -> void: fast_forward_toggled.emit(f))
	time_keeper.time_multiplier_changed.connect(func(m: float) -> void: time_multiplier_changed.emit(m))

	curfew_dir.period_changed.connect(func(p: TimePeriod, n: String) -> void: period_changed.emit(p, n))
	curfew_dir.curfew_warning.connect(func() -> void: curfew_warning.emit())
	curfew_dir.curfew_started.connect(func() -> void: curfew_started.emit())
	curfew_dir.curfew_ended.connect(func() -> void: curfew_ended.emit())
	curfew_dir.night_started.connect(func() -> void: night_started.emit())
	curfew_dir.morning_started.connect(func() -> void: morning_started.emit())

	transition_ctrl.transition_started.connect(func(n: bool, d: float) -> void: transition_started.emit(n, d))
	transition_ctrl.transition_step.connect(func(h: float, c: Color) -> void: transition_step.emit(h, c))
	transition_ctrl.transition_completed.connect(func(n: bool) -> void: transition_completed.emit(n))


func _ready() -> void:
	add_to_group("day_night_cycle")
	transition_ctrl.setup(self, time_keeper, curfew_dir, modulator)
	current_hour = initial_hour
	current_day = initial_day
	_update_lighting()
	curfew_dir.evaluate_all(current_hour, true)


func _process(delta: float) -> void:
	if is_paused or is_transitioning:
		return

	time_keeper.advance_time(delta)
	_update_lighting()
	time_keeper.update_signals()
	curfew_dir.evaluate_all(current_hour, false)


func _update_lighting() -> void:
	if ambient_color_override.a > 0.0:
		color = ambient_color_override
	else:
		color = modulator.get_ambient_color(current_hour)


## Public API Forwarding
func get_color_for_hour(h: float) -> Color: return modulator.get_color_for_hour(h)
func resolve_period(h: float) -> TimePeriod: return curfew_dir.resolve_period(h)
func get_period_tagalog_name(period: TimePeriod) -> String: return curfew_dir.get_period_tagalog_name(period)
func get_period_icon(period: TimePeriod) -> String: return curfew_dir.get_period_icon(period)
func get_time_string_12h() -> String: return time_keeper.get_time_string_12h()
func get_weekday_tagalog(day_num: int) -> String: return time_keeper.get_weekday_tagalog(day_num)
func is_night() -> bool: return curfew_dir.is_night(current_hour)
func is_day() -> bool: return curfew_dir.is_day(current_hour)

func toggle_fast_forward() -> bool: return time_keeper.toggle_fast_forward()
func set_fast_forward(enabled: bool) -> void: time_keeper.set_fast_forward(enabled)

func set_time(hour: float) -> void:
	transition_ctrl.cancel_transition()
	time_keeper.set_time(hour)
	_update_lighting()
	time_keeper.update_signals()
	curfew_dir.evaluate_all(current_hour, true)

func toggle_day_night(duration: float = -1.0) -> void:
	transition_ctrl.toggle_day_night(duration)

func transition_to_time(target_hour: float, duration: float = -1.0, forward_only: bool = true) -> void:
	transition_ctrl.transition_to_time(target_hour, duration, forward_only)

func transition_to_day(duration: float = -1.0) -> void:
	transition_ctrl.transition_to_day(duration)

func transition_to_night(duration: float = -1.0) -> void:
	transition_ctrl.transition_to_night(duration)

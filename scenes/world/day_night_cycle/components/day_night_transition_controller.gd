class_name DayNightTransitionController
extends RefCounted

## Manages smooth atmospheric day/night time-lapse tween transitions.
##
## Offloads Tween interpolation, transition wrapping, and step signal dispatching (<150 lines).

signal transition_started(is_transitioning_to_night: bool, duration: float)
signal transition_step(current_hour: float, current_color: Color)
signal transition_completed(is_night: bool)

const AtmosphereModulator = preload("res://scenes/world/day_night_cycle/components/atmosphere_modulator.gd")
const CurfewDirector = preload("res://scenes/world/day_night_cycle/components/curfew_director.gd")
const DayNightTimeKeeper = preload("res://scenes/world/day_night_cycle/components/day_night_time_keeper.gd")

var host: CanvasModulate
var time_keeper: DayNightTimeKeeper
var curfew_dir: CurfewDirector
var modulator: AtmosphereModulator

var transition_duration: float = 1.8
var day_target_hour: float = 6.0
var night_target_hour: float = 18.0
var transition_trans_type: Tween.TransitionType = Tween.TRANS_SINE
var transition_ease_type: Tween.EaseType = Tween.EASE_IN_OUT

var is_transitioning: bool = false
var _transition_tween: Tween = null
var _transition_start_hour: float = -1.0
var _transition_target_hour: float = -1.0
var _transition_target_is_night: bool = false


func setup(
	p_host: CanvasModulate,
	p_time_keeper: DayNightTimeKeeper,
	p_curfew_dir: CurfewDirector,
	p_modulator: AtmosphereModulator
) -> void:
	host = p_host
	time_keeper = p_time_keeper
	curfew_dir = p_curfew_dir
	modulator = p_modulator


## Toggles between day and night targets with smooth transition.
func toggle_day_night(duration: float = -1.0) -> void:
	var use_duration: float = transition_duration if duration < 0.0 else duration
	var target: float = day_target_hour if curfew_dir.is_night(time_keeper.current_hour) else night_target_hour
	if is_transitioning:
		if is_equal_approx(_transition_target_hour, target):
			return
		transition_to_time(target, use_duration, false)
	else:
		transition_to_time(target, use_duration, true)


## Smoothly animates in-game time to target_hour over duration seconds.
func transition_to_time(target_hour: float, duration: float = -1.0, forward_only: bool = true) -> void:
	var use_duration: float = transition_duration if duration < 0.0 else duration

	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()

	var target_norm: float = fmod(target_hour, 24.0)
	if target_norm < 0.0:
		target_norm += 24.0

	var current_h := time_keeper.current_hour
	var hours_delta: float
	if forward_only:
		hours_delta = fmod(target_norm - current_h + 24.0, 24.0)
		if is_zero_approx(hours_delta):
			hours_delta = 24.0
	else:
		var diff: float = target_norm - current_h
		if diff > 12.0:
			diff -= 24.0
		elif diff < -12.0:
			diff += 24.0
		hours_delta = diff

	if is_zero_approx(hours_delta) or use_duration <= 0.0 or host == null:
		time_keeper.set_time(target_norm)
		if host != null: host.color = modulator.get_ambient_color(target_norm)
		time_keeper.update_signals()
		curfew_dir.evaluate_all(target_norm, true)
		transition_completed.emit(curfew_dir.is_night(target_norm))
		return

	is_transitioning = true
	_transition_start_hour = current_h
	_transition_target_hour = target_norm
	_transition_target_is_night = curfew_dir.is_night(target_norm)
	transition_started.emit(_transition_target_is_night, use_duration)

	var start_virtual_hour: float = current_h
	var total_advance: float = hours_delta
	var tracker := {"days": 0}

	_transition_tween = host.create_tween()
	_transition_tween.set_trans(transition_trans_type)
	_transition_tween.set_ease(transition_ease_type)

	_transition_tween.tween_method(
		func(t: float) -> void:
			var virtual_hour: float = start_virtual_hour + t * total_advance
			var days_elapsed: int = int(floor(virtual_hour / 24.0))
			if days_elapsed != tracker.days:
				var diff_days: int = days_elapsed - tracker.days
				tracker.days = days_elapsed
				time_keeper.current_day += diff_days
				if diff_days > 0:
					time_keeper.day_tick.emit(time_keeper.current_day)

			var h: float = fmod(virtual_hour, 24.0)
			if h < 0.0:
				h += 24.0
			time_keeper.current_hour = h
			if host != null: host.color = modulator.get_ambient_color(h)
			time_keeper.update_signals()
			curfew_dir.evaluate_all(h, false)
			transition_step.emit(h, host.color if host != null else Color.WHITE),
		0.0,
		1.0,
		use_duration
	)

	_transition_tween.tween_callback(
		func() -> void:
			time_keeper.current_hour = target_norm
			if host != null: host.color = modulator.get_ambient_color(target_norm)
			time_keeper.update_signals()
			curfew_dir.evaluate_all(target_norm, true)
			is_transitioning = false
			_transition_start_hour = -1.0
			_transition_target_hour = -1.0
			transition_completed.emit(curfew_dir.is_night(target_norm))
	)


func transition_to_day(duration: float = -1.0) -> void:
	if curfew_dir.is_night(time_keeper.current_hour):
		transition_to_time(day_target_hour, duration, true)
	else:
		transition_to_time(time_keeper.current_hour, duration)


func transition_to_night(duration: float = -1.0) -> void:
	if not curfew_dir.is_night(time_keeper.current_hour):
		transition_to_time(night_target_hour, duration, true)
	else:
		transition_to_time(time_keeper.current_hour, duration)


func cancel_transition() -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	is_transitioning = false
	_transition_start_hour = -1.0
	_transition_target_hour = -1.0

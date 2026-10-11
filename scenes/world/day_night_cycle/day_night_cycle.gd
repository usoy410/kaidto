class_name DayNightCycle
extends CanvasModulate

## Day & Night cycle and curfew scheduler for Project Kaidto.
## Simulates rural Philippine barrio daylight transitions from afternoon playtime (1:00 PM)
## to golden hour sunset (dapit-hapon), curfew / angelus church bells (6:00 PM), and nocturnal
## Tanod patrol darkness.
##
## Backwards compatible with reference signal: day_tick(day)

## Emitted whenever in-game minutes tick forward.
signal time_tick(day: int, hour: int, minute: int)

## Emitted whenever the in-game hour changes.
signal hour_tick(day: int, hour: int)

## Emitted whenever a new day begins (compatible with reference).
signal day_tick(day: int)

## Emitted whenever the atmospheric period changes (e.g. Hapon -> Dapit-hapon -> Orasyon).
signal period_changed(new_period: TimePeriod, period_name: String)

## Emitted at 6:00 PM (18:00) when church bells ring for the Angelus and curfew takes effect.
signal curfew_started()

## Emitted at 5:00 AM when morning curfew is lifted.
signal curfew_ended()

## Emitted when nocturnal hours / darkness begins (18:00 / curfew).
signal night_started()

## Emitted when morning hours / daylight begins (06:00 / dawn).
signal morning_started()

## Emitted when fast-forward testing mode is toggled (e.g. 4x time speed).
signal fast_forward_toggled(is_fast: bool)

## Emitted whenever the time progression multiplier changes.
signal time_multiplier_changed(new_multiplier: float)

## Emitted whenever a smooth day/night transition animation begins.
signal transition_started(is_transitioning_to_night: bool, duration: float)

## Emitted on each step of the smooth transition with the current fractional hour and ambient color.
signal transition_step(current_hour: float, current_color: Color)

## Emitted when a smooth day/night transition animation finishes.
signal transition_completed(is_night: bool)

## Periods of the day reflecting traditional rural Philippine barrio life.
enum TimePeriod {
	DAWN,           ## 05:00 - 06:59 (Bukang-liwayway)
	MORNING,        ## 07:00 - 11:59 (Umaga)
	NOON,           ## 12:00 - 13:59 (Tanghali)
	AFTERNOON,      ## 14:00 - 16:29 (Hapon - Street games / playtime)
	DAPIT_HAPON,    ## 16:30 - 17:59 (Dapit-hapon - Golden hour sunset)
	ANGELUS_CURFEW, ## 18:00 - 18:59 (Orasyon - Church bells, curfew begins)
	DUSK,           ## 19:00 - 20:29 (Takipsilim)
	NIGHT           ## 20:30 - 04:59 (Gabi - Nocturnal Tanod patrols)
}

## Calibrated 24-hour Philippine lighting palette.
## Ambient light colors designed to harmonize with warm halogen flashlight and street lanterns.
const TIME_KEYFRAMES: Array[Dictionary] = [
	{"hour": 0.0, "color": Color(0.07, 0.09, 0.20, 1.0)},
	{"hour": 4.5, "color": Color(0.08, 0.10, 0.22, 1.0)},
	{"hour": 5.5, "color": Color(0.52, 0.45, 0.62, 1.0)},
	{"hour": 6.5, "color": Color(0.88, 0.82, 0.72, 1.0)},
	{"hour": 8.0, "color": Color(0.96, 0.95, 0.92, 1.0)},
	{"hour": 12.0, "color": Color(1.00, 0.98, 0.95, 1.0)},
	{"hour": 13.0, "color": Color(1.00, 0.96, 0.90, 1.0)},
	{"hour": 14.0, "color": Color(1.00, 0.94, 0.84, 1.0)},
	{"hour": 16.5, "color": Color(1.00, 0.80, 0.58, 1.0)},
	{"hour": 17.5, "color": Color(0.98, 0.52, 0.25, 1.0)},
	{"hour": 18.0, "color": Color(0.48, 0.28, 0.52, 1.0)},
	{"hour": 19.0, "color": Color(0.20, 0.18, 0.36, 1.0)},
	{"hour": 20.5, "color": Color(0.08, 0.11, 0.23, 1.0)},
	{"hour": 24.0, "color": Color(0.07, 0.09, 0.20, 1.0)},
]

@export_group("Time Flow")
## In-game starting hour (13.0 = 1:00 PM, beginning of childhood afternoon session).
@export_range(0.0, 24.0, 0.1) var initial_hour: float = 13.0

## Starting day counter.
@export_range(1, 365) var initial_day: int = 1

## In-game minutes that pass per real-world second.
## Default: 1.0 (1 real second = 1 in-game minute -> 1 hour = 60 seconds).
@export_range(0.01, 60.0, 0.01) var minutes_per_second: float = 1.0

## Multiplier applied to time progression (default: 1.0, e.g. 4.0 during fast-forward testing).
@export_range(0.1, 100.0, 0.1) var time_multiplier: float = 1.0

## Target multiplier applied when fast-forward testing mode is active (default: 4.0x).
@export_range(1.0, 20.0, 0.5) var fast_forward_multiplier: float = 4.0

## When true, halts time progression (useful for dialogue or cutscenes).
@export var is_paused: bool = false

## Hour at which curfew begins and Angelus church bells ring (18.0 = 6:00 PM).
@export var curfew_hour: float = 18.0

## Hour at which morning curfew ends (5.0 = 5:00 AM).
@export var curfew_end_hour: float = 5.0

@export_group("Transitions")
## Duration in seconds for smooth day/night transition animations (default: 1.8s).
@export_range(0.1, 10.0, 0.1) var transition_duration: float = 1.8

## In-game target hour when transitioning to daytime (default: 6.0 = 6:00 AM morning daylight).
@export_range(0.0, 24.0, 0.1) var day_target_hour: float = 6.0

## In-game target hour when transitioning to nighttime (default: 18.0 = 6:00 PM curfew / nocturnal).
@export_range(0.0, 24.0, 0.1) var night_target_hour: float = 18.0

## Transition curve type for smooth day/night time travel.
@export var transition_trans_type: Tween.TransitionType = Tween.TRANS_SINE

## Easing curve type for smooth day/night time travel.
@export var transition_ease_type: Tween.EaseType = Tween.EASE_IN_OUT

@export_group("Visuals")
## Optional custom gradient for ambient sky color override.
@export var custom_gradient: Gradient

## Current elapsed hour of the day (0.0 to 24.0).
var current_hour: float = 13.0

## Current day index.
var current_day: int = 1

## Cached integer hour to detect hour changes.
var _last_emitted_hour: int = -1

## Cached integer minute to detect minute changes.
var _last_emitted_minute: int = -1

## Current active atmospheric period.
var current_period: TimePeriod = TimePeriod.AFTERNOON

## Whether curfew is currently in effect.
var is_curfew_active: bool = false

## Whether fast-forward testing mode (4x time flow) is active.
var is_fast_forward: bool = false

## Whether a smooth day/night transition animation is actively in progress.
var is_transitioning: bool = false

## Tracks nocturnal state to detect and emit night/morning transitions.
var _was_night: bool = false

var _transition_tween: Tween = null
var _transition_start_hour: float = -1.0
var _transition_target_hour: float = -1.0
var _transition_target_is_night: bool = false

func _ready() -> void:
	add_to_group("day_night_cycle")
	current_hour = initial_hour
	current_day = initial_day
	_update_lighting()
	_check_period(true)
	_check_curfew(true)
	_check_day_night_transition(true)

func _process(delta: float) -> void:
	if is_paused or is_transitioning:
		return
	
	# Advance time: (minutes_per_second * time_multiplier / 60.0) converts minutes to fractional hours
	current_hour += delta * ((minutes_per_second * time_multiplier) / 60.0)
	
	if current_hour >= 24.0:
		current_hour -= 24.0
		current_day += 1
		day_tick.emit(current_day)
	
	_update_lighting()
	_update_signals()
	_check_period(false)
	_check_curfew(false)
	_check_day_night_transition(false)

## Calculates and applies the ambient CanvasModulate color for the current time.
func _update_lighting() -> void:
	if custom_gradient != null:
		color = custom_gradient.sample(current_hour / 24.0)
	else:
		color = get_color_for_hour(current_hour)

## Linearly interpolates atmospheric ambient color across calibrated time keyframes.
func get_color_for_hour(h: float) -> Color:
	var clamped_h: float = fmod(h, 24.0)
	if clamped_h < 0.0:
		clamped_h += 24.0
	for i in range(TIME_KEYFRAMES.size() - 1):
		var k1: Dictionary = TIME_KEYFRAMES[i]
		var k2: Dictionary = TIME_KEYFRAMES[i + 1]
		if clamped_h >= k1.hour and clamped_h <= k2.hour:
			var span: float = k2.hour - k1.hour
			var t: float = (clamped_h - k1.hour) / span if span > 0.0 else 0.0
			return (k1.color as Color).lerp(k2.color as Color, t)
	return TIME_KEYFRAMES[0].color

## Emits minute and hour signals when in-game integers advance.
func _update_signals() -> void:
	var int_hour: int = int(current_hour) % 24
	var int_min: int = int((current_hour - floor(current_hour)) * 60.0)
	
	if int_min != _last_emitted_minute:
		_last_emitted_minute = int_min
		time_tick.emit(current_day, int_hour, int_min)
	
	if int_hour != _last_emitted_hour:
		_last_emitted_hour = int_hour
		hour_tick.emit(current_day, int_hour)

## Checks whether the atmospheric period transitioned and emits signal.
func _check_period(force: bool) -> void:
	var new_period: TimePeriod = resolve_period(current_hour)
	if new_period != current_period or force:
		current_period = new_period
		period_changed.emit(current_period, get_period_tagalog_name(current_period))

## Checks curfew state transitions (6:00 PM curfew trigger and 5:00 AM lifting).
func _check_curfew(force: bool) -> void:
	var should_be_curfew: bool = (current_hour >= curfew_hour or current_hour < curfew_end_hour)
	if should_be_curfew != is_curfew_active or force:
		is_curfew_active = should_be_curfew
		if is_curfew_active:
			curfew_started.emit()
		else:
			curfew_ended.emit()

## Resolves hour to appropriate TimePeriod.
func resolve_period(h: float) -> TimePeriod:
	if h < 5.0 or h >= 20.5:
		return TimePeriod.NIGHT
	elif h < 7.0:
		return TimePeriod.DAWN
	elif h < 12.0:
		return TimePeriod.MORNING
	elif h < 14.0:
		return TimePeriod.NOON
	elif h < 16.5:
		return TimePeriod.AFTERNOON
	elif h < 18.0:
		return TimePeriod.DAPIT_HAPON
	elif h < 19.0:
		return TimePeriod.ANGELUS_CURFEW
	return TimePeriod.DUSK

## Returns culturally authentic Tagalog name for the period.
func get_period_tagalog_name(period: TimePeriod) -> String:
	match period:
		TimePeriod.DAWN:
			return "Bukang-liwayway"
		TimePeriod.MORNING:
			return "Umaga"
		TimePeriod.NOON:
			return "Tanghali"
		TimePeriod.AFTERNOON:
			return "Hapon"
		TimePeriod.DAPIT_HAPON:
			return "Dapit-hapon"
		TimePeriod.ANGELUS_CURFEW:
			return "Orasyon"
		TimePeriod.DUSK:
			return "Takipsilim"
		TimePeriod.NIGHT:
			return "Gabi"
		_:
			return "Oras"

## Returns period emoji icon.
func get_period_icon(period: TimePeriod) -> String:
	match period:
		TimePeriod.DAWN:
			return "🌅"
		TimePeriod.MORNING:
			return "☀️"
		TimePeriod.NOON:
			return "☀️"
		TimePeriod.AFTERNOON:
			return "🌤️"
		TimePeriod.DAPIT_HAPON:
			return "🌇"
		TimePeriod.ANGELUS_CURFEW:
			return "🔔"
		TimePeriod.DUSK:
			return "🌆"
		TimePeriod.NIGHT:
			return "🌙"
		_:
			return "⏰"

## Returns 12-hour formatted time string (e.g. "1:00 PM").
func get_time_string_12h() -> String:
	var int_hour: int = int(current_hour) % 24
	var int_min: int = int((current_hour - floor(current_hour)) * 60.0)
	var period_str: String = "AM" if int_hour < 12 else "PM"
	var display_hour: int = int_hour % 12
	if display_hour == 0:
		display_hour = 12
	return "%02d:%02d %s" % [display_hour, int_min, period_str]

## Returns Tagalog day of the week based on day index.
func get_weekday_tagalog(day_num: int) -> String:
	var days: Array[String] = ["Lunes", "Martes", "Miyerkules", "Huwebes", "Biyernes", "Sabado", "Linggo"]
	return days[(day_num - 1) % 7]

## Returns whether the current hour is considered night / nocturnal curfew darkness (18:00 to 06:00).
func is_night() -> bool:
	return current_hour >= curfew_hour or current_hour < 6.0

## Returns whether the current hour is considered daytime / morning hours (06:00 to 18:00).
func is_day() -> bool:
	return not is_night()

## Checks nocturnal state transitions and emits night_started / morning_started.
func _check_day_night_transition(force: bool = false) -> void:
	var now_night := is_night()
	if now_night != _was_night or force:
		_was_night = now_night
		if now_night:
			night_started.emit()
		else:
			morning_started.emit()

## Jumps directly to a specified hour (useful for testing or event triggers).
func set_time(hour: float) -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	is_transitioning = false
	_transition_start_hour = -1.0
	_transition_target_hour = -1.0
	current_hour = fmod(hour, 24.0)
	if current_hour < 0.0:
		current_hour += 24.0
	_update_lighting()
	_update_signals()
	_check_period(true)
	_check_curfew(true)
	_check_day_night_transition(true)

## Toggles fast-forward testing mode (4x time progression).
func toggle_fast_forward() -> bool:
	set_fast_forward(not is_fast_forward)
	return is_fast_forward

## Sets fast-forward testing state explicitly.
func set_fast_forward(enabled: bool) -> void:
	is_fast_forward = enabled
	time_multiplier = fast_forward_multiplier if is_fast_forward else 1.0
	fast_forward_toggled.emit(is_fast_forward)
	time_multiplier_changed.emit(time_multiplier)

## Switches or transitions between daytime and nighttime with a smooth, atmospheric color transition animation.
## When currently daytime, smoothly transitions to 6:00 PM (18:00 curfew / nightfall).
## When currently nighttime, smoothly transitions to 6:00 AM (06:00 daylight / morning).
## If invoked while a transition is already in-flight, ignores duplicate triggers toward the same target
## or redirects smoothly toward the opposite state without sudden resets.
func toggle_day_night(duration: float = -1.0) -> void:
	var use_duration: float = transition_duration if duration < 0.0 else duration
	var target: float = day_target_hour if is_night() else night_target_hour
	if is_transitioning:
		if is_equal_approx(_transition_target_hour, target):
			return
		transition_to_time(target, use_duration, false)
	else:
		transition_to_time(target, use_duration, true)

## Smoothly animates in-game time from the current hour to [param target_hour] over [param duration] seconds.
## The CanvasModulate ambient sky color continuously sweeps across every authentic Philippine lighting keyframe
## (golden hour sunset, dusk purple, deep night, lilac dawn, bright morning sunlight) rather than jumping instantly.
func transition_to_time(target_hour: float, duration: float = -1.0, forward_only: bool = true) -> void:
	var use_duration: float = transition_duration if duration < 0.0 else duration
	
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	
	var target_norm: float = fmod(target_hour, 24.0)
	if target_norm < 0.0:
		target_norm += 24.0
	
	var hours_delta: float
	if forward_only:
		hours_delta = fmod(target_norm - current_hour + 24.0, 24.0)
		if is_zero_approx(hours_delta):
			hours_delta = 24.0
	else:
		var diff: float = target_norm - current_hour
		if diff > 12.0:
			diff -= 24.0
		elif diff < -12.0:
			diff += 24.0
		hours_delta = diff
	
	if is_zero_approx(hours_delta) or use_duration <= 0.0:
		set_time(target_norm)
		transition_completed.emit(is_night())
		return
	
	is_transitioning = true
	_transition_start_hour = current_hour
	_transition_target_hour = target_norm
	_transition_target_is_night = (target_norm >= curfew_hour or target_norm < 6.0)
	transition_started.emit(_transition_target_is_night, use_duration)
	
	var start_virtual_hour: float = current_hour
	var total_advance: float = hours_delta
	var tracker := {"days": 0}
	
	_transition_tween = create_tween()
	_transition_tween.set_trans(transition_trans_type)
	_transition_tween.set_ease(transition_ease_type)
	
	_transition_tween.tween_method(
		func(t: float) -> void:
			var virtual_hour: float = start_virtual_hour + t * total_advance
			var days_elapsed: int = int(floor(virtual_hour / 24.0))
			if days_elapsed != tracker.days:
				var diff_days: int = days_elapsed - tracker.days
				tracker.days = days_elapsed
				current_day += diff_days
				if diff_days > 0:
					day_tick.emit(current_day)
			
			var h: float = fmod(virtual_hour, 24.0)
			if h < 0.0:
				h += 24.0
			current_hour = h
			_update_lighting()
			_update_signals()
			_check_period(false)
			_check_curfew(false)
			_check_day_night_transition(false)
			transition_step.emit(current_hour, color),
		0.0,
		1.0,
		use_duration
	)
	
	_transition_tween.tween_callback(
		func() -> void:
			current_hour = target_norm
			_update_lighting()
			_update_signals()
			_check_period(true)
			_check_curfew(true)
			_check_day_night_transition(true)
			is_transitioning = false
			_transition_start_hour = -1.0
			_transition_target_hour = -1.0
			transition_completed.emit(is_night())
	)

## Smoothly transitions to daytime hours (default: 6:00 AM morning daylight).
func transition_to_day(duration: float = -1.0) -> void:
	if is_night():
		transition_to_time(day_target_hour, duration, true)
	else:
		transition_to_time(current_hour, duration)

## Smoothly transitions to nighttime hours (default: 6:00 PM curfew / nocturnal).
func transition_to_night(duration: float = -1.0) -> void:
	if not is_night():
		transition_to_time(night_target_hour, duration, true)
	else:
		transition_to_time(current_hour, duration)

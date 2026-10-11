class_name DayNightTimeKeeper
extends RefCounted

## Manages continuous in-game time advancement, rollover, ticks, and fast-forward state.
##
## Offloads time progression calculation, 12h string formatting, and signal dispatching (<150 lines).

## Emitted whenever in-game minutes tick forward.
signal time_tick(day: int, hour: int, minute: int)

## Emitted whenever the in-game hour changes.
signal hour_tick(day: int, hour: int)

## Emitted whenever a new day begins.
signal day_tick(day: int)

## Emitted when fast-forward testing mode is toggled (e.g. 4x time speed).
signal fast_forward_toggled(is_fast: bool)

## Emitted whenever the time progression multiplier changes.
signal time_multiplier_changed(new_multiplier: float)

## Current elapsed hour of the day (0.0 to 24.0).
var current_hour: float = 13.0

## Current day index.
var current_day: int = 1

## In-game minutes that pass per real-world second.
var minutes_per_second: float = 1.0

## Multiplier applied to time progression (default: 1.0).
var time_multiplier: float = 1.0

## Target multiplier applied when fast-forward mode is active (default: 4.0x).
var fast_forward_multiplier: float = 4.0

## When true, halts time progression.
var is_paused: bool = false

## Whether fast-forward mode is active.
var is_fast_forward: bool = false

var _last_emitted_hour: int = -1
var _last_emitted_minute: int = -1


## Advances time according to delta, minutes_per_second, and time_multiplier.
## Returns the number of days rolled over (e.g. 1 when crossing midnight).
func advance_time(delta: float) -> int:
	if is_paused:
		return 0

	current_hour += delta * ((minutes_per_second * time_multiplier) / 60.0)
	var days_rolled: int = 0

	if current_hour >= 24.0:
		days_rolled = int(floor(current_hour / 24.0))
		current_hour = fmod(current_hour, 24.0)
		current_day += days_rolled
		day_tick.emit(current_day)

	return days_rolled


## Normalizes and sets current_hour directly.
func set_time(hour: float) -> void:
	current_hour = fmod(hour, 24.0)
	if current_hour < 0.0:
		current_hour += 24.0


## Emits minute and hour signals when in-game integers advance.
func update_signals() -> void:
	var int_hour: int = int(current_hour) % 24
	var int_min: int = int((current_hour - floor(current_hour)) * 60.0)

	if int_min != _last_emitted_minute:
		_last_emitted_minute = int_min
		time_tick.emit(current_day, int_hour, int_min)

	if int_hour != _last_emitted_hour:
		_last_emitted_hour = int_hour
		hour_tick.emit(current_day, int_hour)


## Returns 12-hour formatted time string (e.g. "01:00 PM").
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


## Toggles fast-forward testing mode.
func toggle_fast_forward() -> bool:
	set_fast_forward(not is_fast_forward)
	return is_fast_forward


## Sets fast-forward mode state explicitly.
func set_fast_forward(enabled: bool) -> void:
	is_fast_forward = enabled
	time_multiplier = fast_forward_multiplier if is_fast_forward else 1.0
	fast_forward_toggled.emit(is_fast_forward)
	time_multiplier_changed.emit(time_multiplier)

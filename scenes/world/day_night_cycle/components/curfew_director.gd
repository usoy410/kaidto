class_name CurfewDirector
extends RefCounted

## Manages barrio cultural time periods, curfew states, and day/night state transitions.
##
## Offloads Philippine time period categorization, curfew hours, and transition triggers (<150 lines).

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

## Emitted whenever the atmospheric period changes.
signal period_changed(new_period: TimePeriod, period_name: String)

## Emitted at 6:00 PM (18:00) when church bells ring for the Angelus and curfew takes effect.
signal curfew_started()

## Emitted at 5:00 AM when morning curfew is lifted.
signal curfew_ended()

## Emitted when nocturnal hours / darkness begins (18:00 / curfew).
signal night_started()

## Emitted when morning hours / daylight begins (06:00 / dawn).
signal morning_started()

## Hour at which curfew begins and Angelus church bells ring (18.0 = 6:00 PM).
var curfew_hour: float = 18.0

## Hour at which morning curfew ends (5.0 = 5:00 AM).
var curfew_end_hour: float = 5.0

## Current active atmospheric period.
var current_period: TimePeriod = TimePeriod.AFTERNOON

## Whether curfew is currently in effect.
var is_curfew_active: bool = false

## Tracks nocturnal state to detect and emit night/morning transitions.
var _was_night: bool = false


## Evaluates period, curfew, and nocturnal transitions in a single call.
func evaluate_all(hour: float, force: bool = false) -> void:
	check_period(hour, force)
	check_curfew(hour, force)
	check_day_night_transition(hour, force)


## Checks whether the atmospheric period transitioned and emits signal.
func check_period(hour: float, force: bool = false) -> void:
	var new_period: TimePeriod = resolve_period(hour)
	if new_period != current_period or force:
		current_period = new_period
		period_changed.emit(current_period, get_period_tagalog_name(current_period))


## Checks curfew state transitions (6:00 PM curfew trigger and 5:00 AM lifting).
func check_curfew(hour: float, force: bool = false) -> void:
	var should_be_curfew: bool = (hour >= curfew_hour or hour < curfew_end_hour)
	if should_be_curfew != is_curfew_active or force:
		is_curfew_active = should_be_curfew
		if is_curfew_active:
			curfew_started.emit()
		else:
			curfew_ended.emit()


## Checks nocturnal state transitions and emits night_started / morning_started.
func check_day_night_transition(hour: float, force: bool = false) -> void:
	var now_night := is_night(hour)
	if now_night != _was_night or force:
		_was_night = now_night
		if now_night:
			night_started.emit()
		else:
			morning_started.emit()


## Returns whether the hour is considered nocturnal curfew darkness (18:00 to 06:00).
func is_night(hour: float) -> bool:
	return hour >= curfew_hour or hour < 6.0


## Returns whether the hour is considered daytime / morning hours (06:00 to 18:00).
func is_day(hour: float) -> bool:
	return not is_night(hour)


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
		TimePeriod.DAWN: return "Bukang-liwayway"
		TimePeriod.MORNING: return "Umaga"
		TimePeriod.NOON: return "Tanghali"
		TimePeriod.AFTERNOON: return "Hapon"
		TimePeriod.DAPIT_HAPON: return "Dapit-hapon"
		TimePeriod.ANGELUS_CURFEW: return "Orasyon"
		TimePeriod.DUSK: return "Takipsilim"
		TimePeriod.NIGHT: return "Gabi"
		_: return "Oras"


## Returns period emoji icon.
func get_period_icon(period: TimePeriod) -> String:
	match period:
		TimePeriod.DAWN: return "🌅"
		TimePeriod.MORNING: return "☀️"
		TimePeriod.NOON: return "☀️"
		TimePeriod.AFTERNOON: return "🌤️"
		TimePeriod.DAPIT_HAPON: return "🌇"
		TimePeriod.ANGELUS_CURFEW: return "🔔"
		TimePeriod.DUSK: return "🌆"
		TimePeriod.NIGHT: return "🌙"
		_: return "⏰"

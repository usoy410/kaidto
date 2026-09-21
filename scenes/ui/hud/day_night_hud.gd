class_name DayNightHUD
extends CanvasLayer

## Cozy Barrio Life HUD displaying the in-game clock, day counter, period badge,
## and Angelus / Curfew alert banner for Project Kaidto.
##
## Subscribes to DayNightCycle signals and provides developer hotkeys for rapid time testing.

@export_group("References")
## Reference to the active DayNightCycle in the scene.
## If null, attempts to find one dynamically at runtime.
@export var day_night_cycle: DayNightCycle

@export_group("Configuration")
## When enabled, keys T (advance 1h), C (jump to 17:55 curfew eve), N (jump to night),
## and P (pause/resume) can be used for rapid feature testing during development.
@export var enable_debug_keys: bool = true

@onready var clock_label: Label = %ClockLabel
@onready var day_label: Label = %DayLabel
@onready var period_badge: Label = %PeriodBadge
@onready var curfew_banner: PanelContainer = %CurfewBanner
@onready var curfew_title: Label = %CurfewTitle
@onready var curfew_subtitle: Label = %CurfewSubtitle

var _banner_tween: Tween

func _ready() -> void:
	if day_night_cycle == null:
		day_night_cycle = _find_day_night_cycle()
	
	if day_night_cycle != null:
		day_night_cycle.time_tick.connect(_on_time_tick)
		day_night_cycle.period_changed.connect(_on_period_changed)
		day_night_cycle.curfew_started.connect(_on_curfew_started)
		day_night_cycle.curfew_ended.connect(_on_curfew_ended)
		_refresh_display()
	
	curfew_banner.modulate.a = 0.0
	curfew_banner.visible = false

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
			# Jump to 17:55 (5 minutes before Angelus curfew) to test curfew triggers
			day_night_cycle.set_time(17.916)
		KEY_N:
			# Jump directly to 21:00 (full night Tanod patrol hours)
			day_night_cycle.set_time(21.0)
		KEY_P:
			day_night_cycle.is_paused = not day_night_cycle.is_paused

## Dynamically locates the DayNightCycle instance in the current tree if not explicitly assigned.
func _find_day_night_cycle() -> DayNightCycle:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		for child in tree.current_scene.get_children():
			if child is DayNightCycle:
				return child
	return null

## Refreshes clock, day, and period display using DayNightCycle state.
func _refresh_display() -> void:
	if day_night_cycle == null:
		return
	var d: int = day_night_cycle.current_day
	var weekday: String = day_night_cycle.get_weekday_tagalog(d)
	day_label.text = "Araw %d • %s" % [d, weekday]
	clock_label.text = day_night_cycle.get_time_string_12h()
	_update_period_display(day_night_cycle.current_period)

func _on_time_tick(day: int, _hour: int, _minute: int) -> void:
	var weekday: String = day_night_cycle.get_weekday_tagalog(day)
	day_label.text = "Araw %d • %s" % [day, weekday]
	clock_label.text = day_night_cycle.get_time_string_12h()

func _on_period_changed(new_period: DayNightCycle.TimePeriod, _period_name: String) -> void:
	_update_period_display(new_period)

func _update_period_display(period: DayNightCycle.TimePeriod) -> void:
	var icon_str: String = day_night_cycle.get_period_icon(period)
	var name_str: String = day_night_cycle.get_period_tagalog_name(period)
	period_badge.text = "%s %s" % [icon_str, name_str]
	
	# Tint period badge to match daylight stage
	match period:
		DayNightCycle.TimePeriod.DAPIT_HAPON:
			period_badge.modulate = Color(1.0, 0.75, 0.4)
		DayNightCycle.TimePeriod.ANGELUS_CURFEW:
			period_badge.modulate = Color(1.0, 0.4, 0.4)
		DayNightCycle.TimePeriod.NIGHT, DayNightCycle.TimePeriod.DUSK:
			period_badge.modulate = Color(0.65, 0.75, 1.0)
		_:
			period_badge.modulate = Color(1.0, 0.95, 0.75)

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

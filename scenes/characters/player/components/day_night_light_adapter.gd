class_name DayNightLightAdapter
extends RefCounted

## Adapts player lighting (ambient ground circle light and figure glow) to the DayNightCycle.
##
## Automatically illuminates the warm ground light during curfew and nighttime hours,
## fades it during morning daylight, and manages the subtle player figure glow.

var circle_light: PointLight2D
var player_glow: PointLight2D
var day_night_cycle: DayNightCycle
var host_node: Node

var auto_circle_light: bool = true
var circle_light_energy: float = 0.8:
	set(value):
		circle_light_energy = value
		if circle_light != null and circle_light.enabled:
			circle_light.energy = circle_light_energy

var circle_light_enabled: bool = false:
	set(value):
		circle_light_enabled = value
		if circle_light != null:
			circle_light.enabled = circle_light_enabled

var circle_light_color: Color = Color(0.98, 0.94, 0.82, 0.85):
	set(value):
		circle_light_color = value
		if circle_light != null:
			circle_light.color = circle_light_color

var player_glow_enabled: bool = true:
	set(value):
		player_glow_enabled = value
		if player_glow != null:
			player_glow.enabled = player_glow_enabled

var player_glow_energy: float = 0.45:
	set(value):
		player_glow_energy = value
		if player_glow != null:
			player_glow.energy = player_glow_energy

var player_glow_color: Color = Color(0.90, 0.92, 0.96, 1.0):
	set(value):
		player_glow_color = value
		if player_glow != null:
			player_glow.color = player_glow_color

var _tween: Tween


## Initializes light nodes and configures baseline rendering parameters.
func setup(circle_node: PointLight2D, glow_node: PointLight2D, cycle: DayNightCycle, host: Node) -> void:
	circle_light = circle_node
	player_glow = glow_node
	day_night_cycle = cycle
	host_node = host

	if circle_light != null:
		circle_light.color = circle_light_color
		circle_light.show_behind_parent = true
		circle_light.z_index = -1
		circle_light.energy = circle_light_energy if circle_light_enabled else 0.0
		circle_light.enabled = circle_light_enabled

	if player_glow != null:
		player_glow.enabled = player_glow_enabled
		player_glow.energy = player_glow_energy
		player_glow.color = player_glow_color

	bind_cycle(day_night_cycle)


## Connects listeners to DayNightCycle signals for automatic day/night lighting response.
func bind_cycle(cycle: DayNightCycle) -> void:
	day_night_cycle = cycle
	if day_night_cycle == null:
		return

	if not day_night_cycle.time_tick.is_connected(_on_day_night_time_tick):
		day_night_cycle.time_tick.connect(_on_day_night_time_tick)
	if not day_night_cycle.period_changed.is_connected(_on_day_night_period_changed):
		day_night_cycle.period_changed.connect(_on_day_night_period_changed)
	if not day_night_cycle.night_started.is_connected(_on_night_started):
		day_night_cycle.night_started.connect(_on_night_started)
	if not day_night_cycle.morning_started.is_connected(_on_morning_started):
		day_night_cycle.morning_started.connect(_on_morning_started)

	update_for_time(day_night_cycle.current_hour, true)


## Updates ground circle light visibility depending on time of day.
func update_for_time(hour: float, immediate: bool = false) -> void:
	if not auto_circle_light or circle_light == null:
		return

	var is_night_time: bool = false
	if day_night_cycle != null:
		is_night_time = day_night_cycle.is_night()
	else:
		is_night_time = (hour >= 18.0 or hour < 6.0)

	set_circle_light_visible(is_night_time, immediate)


## Controls ground circle light visibility with smooth energy tweening during transitions.
func set_circle_light_visible(visible_state: bool, immediate: bool = false) -> void:
	if circle_light == null:
		return

	if _tween != null and _tween.is_valid():
		_tween.kill()

	if immediate:
		circle_light_enabled = visible_state
		circle_light.enabled = visible_state
		circle_light.energy = circle_light_energy if visible_state else 0.0
		return

	if host_node == null or not host_node.is_inside_tree():
		circle_light_enabled = visible_state
		circle_light.enabled = visible_state
		circle_light.energy = circle_light_energy if visible_state else 0.0
		return

	if visible_state:
		circle_light_enabled = true
		circle_light.enabled = true
		_tween = host_node.create_tween()
		_tween.tween_property(circle_light, "energy", circle_light_energy, 1.0)
	else:
		_tween = host_node.create_tween()
		_tween.tween_property(circle_light, "energy", 0.0, 1.0)
		_tween.tween_callback(func() -> void:
			if circle_light != null:
				circle_light.enabled = false
			circle_light_enabled = false
		)


func _on_day_night_time_tick(_d: int, hour: int, _m: int) -> void:
	if auto_circle_light:
		update_for_time(float(hour), false)


func _on_day_night_period_changed(_p: DayNightCycle.TimePeriod, _name: String) -> void:
	if auto_circle_light and day_night_cycle != null:
		update_for_time(day_night_cycle.current_hour, false)


func _on_night_started() -> void:
	if auto_circle_light:
		set_circle_light_visible(true, false)


func _on_morning_started() -> void:
	if auto_circle_light:
		set_circle_light_visible(false, false)

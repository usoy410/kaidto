class_name BarrioResident
extends Node2D

## Ambient residents are never playmates, colliders, hiding destinations or sound cues.
var portrait: Texture2D
var home := Vector2.ZERO
var stops := PackedVector2Array()
var chicken := false
var greeting_name := "Aling Nena"
var sprite: Sprite2D
var bubble: Label
var route := PackedVector2Array()
var stop_index := 0
var pause := 2.0
var speaking := 0.0
var time := 0.0
var was_night := false
var cycle: DayNightCycle

func _ready() -> void:
	z_index = 1
	cycle = NodeUtils.find_day_night_cycle(self)
	sprite = Sprite2D.new()
	sprite.texture = portrait
	sprite.offset.y = -portrait.get_height() * 0.5 + 3.0
	add_child(sprite)
	bubble = Label.new()
	bubble.position = Vector2(-135, -125)
	bubble.size = Vector2(270, 60)
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.add_theme_font_size_override("font_size", 18)
	bubble.add_theme_color_override("font_shadow_color", Color("382219"))
	bubble.add_theme_constant_override("shadow_offset_x", 2)
	bubble.add_theme_constant_override("shadow_offset_y", 2)
	bubble.hide()
	add_child(bubble)

func _physics_process(delta: float) -> void:
	time += delta
	speaking = maxf(0.0, speaking - delta)
	var night := cycle != null and cycle.is_night()
	if night != was_night:
		was_night = night
		route = PlaymatePathPlanner.find_path(global_position, home, get_world_2d().direct_space_state)
		pause = 0.0
	if speaking > 0.0: return
	pause -= delta
	if route.is_empty():
		sprite.position.y = 0.0
		if pause > 0.0 or night or stops.is_empty(): return
		var goal := stops[stop_index % stops.size()]
		stop_index += 1
		route = PlaymatePathPlanner.find_path(global_position, goal, get_world_2d().direct_space_state)
		pause = 4.0 if chicken else 8.0
		return
	var step := global_position.move_toward(route[0], (18.0 if chicken else 28.0) * delta)
	if not PlaymatePathPlanner.is_segment_clear(global_position, step, get_world_2d().direct_space_state):
		route.clear()
		pause = 2.0
		return
	sprite.flip_h = step.x < global_position.x
	global_position = step
	sprite.position.y = -absf(sin(time * (9.0 if chicken else 6.0))) * 1.5
	if global_position.distance_to(route[0]) < 2.0: route.remove_at(0)

func greet() -> void:
	var hour := cycle.current_hour if cycle != null else 13.0
	bubble.text = greeting_name + ":\n" + ("Gabi na, ingat sa pag-uwi!" if hour >= 18.0 or hour < 6.0 else ("Magandang hapon! Dahan-dahan sa laro." if hour >= 12.0 else "Magandang umaga! Ang ganda ng araw."))
	speaking = 4.0
	bubble.show()

class_name BarrioResident
extends Node2D

## Ambient residents animate and navigate, but never join Taguan or block routes.
var animation_frames: SpriteFrames
var home := Vector2.ZERO
var stops := PackedVector2Array()
var chicken := false
var party_playmate := false
var greeting_name := "Aling Nena"
var sprite: AnimatedSprite2D
var bubble: Label
var route := PackedVector2Array()
var stop_index := 0
var pause := 2.0
var speaking := 0.0
var was_resting := false
var cycle: DayNightCycle
var routine_offset := 0.0
var _facing := Direction8.FacingDirection.SOUTH
var _animator := PlayerAnimator.new()
var chicken_behavior: ChickenBehavior
var _ambient_delta := 0.0
var _party_speed := 0.0
var _party_destination := Vector2.ZERO

func _ready() -> void:
	z_index = 1
	cycle = NodeUtils.find_day_night_cycle(self)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = animation_frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.offset.y = -17.0 if chicken else -60.0
	add_child(sprite)
	_animator.setup(sprite)
	_set_pose(false)
	if chicken: chicken_behavior = ChickenBehavior.new(self)
	bubble = Label.new()
	bubble.position = Vector2(-105, -190)
	bubble.size = Vector2(210, 70)
	bubble.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.add_theme_font_size_override("font_size", 18)
	bubble.add_theme_color_override("font_color", MenuStyle.INK)
	bubble.add_theme_stylebox_override("normal", MenuStyle.panel())
	bubble.hide()
	add_child(bubble)

func should_rest() -> bool:
	if cycle == null: return false
	return cycle.current_hour >= cycle.curfew_hour - 0.5 or cycle.current_hour < 6.0

func _physics_process(delta: float) -> void:
	if _party_speed == 0.0 and GraphicsProfile.adaptive_active and not GraphicsProfile.near_camera(self,250):
		sprite.pause()
		_ambient_delta += delta
		if _ambient_delta < GraphicsProfile.activity_interval(): return
		delta = _ambient_delta
	_ambient_delta = 0.0
	speaking = maxf(0.0, speaking - delta)
	if speaking == 0.0 and bubble.visible: bubble.hide()
	if _party_speed > 0.0:
		_walk_route(delta, _party_speed)
		return
	var resting := should_rest()
	if resting != was_resting:
		was_resting = resting
		route.clear()
		pause = 0.0
	if chicken_behavior != null: chicken_behavior.tick(delta, resting)
	if speaking > 0.0:
		_set_pose(false)
		return
	if route.is_empty():
		_set_pose(false)
		pause -= delta
		if pause > 0.0: return
		if resting:
			if global_position.distance_to(home) < 2.0: return
			# Retry a blocked return, rather than remaining stranded all night.
			route = PlaymatePathPlanner.find_path(global_position, home, get_world_2d().direct_space_state)
		else:
			_plan_next_stop()
		if route.is_empty(): pause = 1.0 + routine_offset
		return
	_walk_route(delta, chicken_behavior.speed() if chicken else 28.0)

func _walk_route(delta: float, speed: float) -> void:
	if route.is_empty():
		_set_pose(false)
		return
	var direction := global_position.direction_to(route[0])
	var step := global_position.move_toward(route[0], speed * delta)
	if not PlaymatePathPlanner.is_segment_clear(global_position, step, get_world_2d().direct_space_state):
		route.clear()
		pause = 1.0
		_set_pose(false)
		return
	global_position = step
	_set_pose(true, direction)
	if global_position.distance_to(route[0]) < 1.0:
		route.remove_at(0)
		if route.is_empty():
			# Dwell starts after arrival; travel time never consumes the pause.
			pause = chicken_behavior.rng.randf_range(1.5, 4.5) if chicken else 4.0 + routine_offset
			_set_pose(false)

func follow_party(destination: Vector2, speed: float) -> void:
	var joining := _party_speed == 0.0
	_party_speed = speed
	if global_position.distance_to(destination) <= 12.0:
		route.clear()
		return
	if joining or _party_destination.distance_to(destination) > 14.0 or route.is_empty():
		_party_destination = destination
		route = PlaymatePathPlanner.find_path(global_position, destination, get_world_2d().direct_space_state)

func stop_following_party() -> void:
	_party_speed = 0.0
	route.clear()
	pause = 0.0

func _plan_next_stop() -> void:
	if chicken_behavior != null:
		chicken_behavior.plan_roam()
		return
	for _attempt in stops.size():
		var goal := stops[stop_index % stops.size()]
		stop_index += 1
		if global_position.distance_to(goal) < 3.0: continue
		route = PlaymatePathPlanner.find_path(global_position, goal, get_world_2d().direct_space_state)
		if not route.is_empty(): return

func _set_pose(moving: bool, direction := Vector2.ZERO) -> void:
	if not moving and chicken_behavior != null: chicken_behavior.stop_fleeing()
	if moving: _facing = Direction8.from_vector(direction)
	if not GraphicsProfile.animate(self):
		sprite.pause()
		return
	if chicken:
		if moving and absf(direction.x) > 0.05: sprite.flip_h = direction.x < 0.0
		var flying := moving and chicken_behavior != null and chicken_behavior.fluttering
		var pose := ("east_fly" if flying else "east_walk") if moving else ("east_rest" if should_rest() else "east_peck")
		sprite.speed_scale = 1.8 if moving and not flying and chicken_behavior != null and chicken_behavior.fleeing else 1.0
		if not moving and chicken_behavior != null: chicken_behavior.stop_fleeing()
		if sprite.animation != pose or not sprite.is_playing(): sprite.play(pose)
	else:
		if moving: _facing = Direction8.from_vector(direction)
		_animator.update_animation(_facing, moving, false, 28.0, 28.0)
		if not sprite.is_playing(): sprite.play()

func greet() -> void:
	if party_playmate:
		speak("Kumusta? Tara, laro tayo!")
		return
	var hour := cycle.current_hour if cycle != null else 13.0
	speak("Gabi na, ingat sa pag-uwi!" if hour >= 18.0 or hour < 6.0 else ("Magandang hapon! Dahan-dahan sa laro." if hour >= 12.0 else "Magandang umaga! Ang ganda ng araw."))

func speak(message: String) -> void:
	bubble.text = greeting_name + ":\n" + message
	speaking = 4.0
	_set_pose(false)
	bubble.show()

extends SceneTree

## Drive real viewport input delivery, not the HUD callback or controller setter.
var failures := 0
var transitions := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func touch(index: int, at: Vector2, down: bool, canceled := false):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func tap(index: int, at: Vector2):
	touch(index,at,true)
	await process_frame
	touch(index,at,false)
	await process_frame
func run():
	root.size = Vector2i(1080,720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame
	var player: Player = map.get_node("Player")
	player.set_physics_process(false)
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	var button: ActionButton = map.find_child("ActionButtons",true,false).flashlight_button
	var at := button.get_global_rect().get_center()
	var movement: MovementController = map.find_child("MovementController",true,false)
	button.get_parent().show()
	movement.show()
	await process_frame
	var move_at := movement.get_global_rect().get_center() + Vector2(25,0)
	player.flashlight_toggled.connect(func(_on): transitions += 1)
	for hour in [6.1,12.0,20.0]:
		clock.set_time(hour)
		for moving in [false,true]:
			if moving: touch(0,move_at,true)
			for i in 30:
				player.movement_ctrl.is_crouching = i % 2 == 0
				player.facing_direction = i % 8
				player._update_animation(moving)
				var old := player.is_flashlight_on()
				var count := transitions
				await tap(1 if moving else 0,at)
				check(transitions == count+1 and player.is_flashlight_on() != old,"One transition per tap, hour=%s moving=%s tap=%s" % [hour,moving,i])
				check(player.get_node("HeldFlashlight").visible == player.is_flashlight_on(),"Held prop agrees with power in all poses")
			if moving:
				check(player.touch_movement_vector.length() > 0.0,"Second-finger taps preserve movement ownership")
				touch(0,move_at,false)
	var count := transitions
	touch(0,at,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = at + Vector2(-200,0)
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	touch(0,drag.position,false)
	await process_frame
	check(transitions == count,"Dragging outside cancels the activation")
	player.flashlight_ctrl.locked = true
	await process_frame
	count = transitions
	await tap(0,at)
	check(transitions == count and not player.is_flashlight_on(),"Counting lock rejects HUD taps")
	player.flashlight_ctrl.locked = false
	await process_frame
	await tap(0,at)
	check(player.is_flashlight_on(),"Unlock restores HUD interaction")
	map.free()
	await process_frame
	print("FLASHLIGHT TOUCH: ",failures," failures; 180 viewport taps tested")
	quit(1 if failures else 0)

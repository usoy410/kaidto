extends SceneTree

## Shared stamina rules plus movement, touch/keyboard state, and HUD integration.
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var stamina := StaminaController.new()
	stamina.update(2.0, true, true)
	_check(is_equal_approx(stamina.current, 50), "Moving sprint drains 25 points per second")
	stamina.update(2.0, true, true)
	_check(stamina.current == 0 and stamina.exhausted, "Empty stamina locks sprint")
	_check(stamina.get_speed(120, 200, true) == 70, "Exhaustion forces slow walk")
	stamina.update(1.0, true, true)
	_check(stamina.exhausted and stamina.current == 15, "Holding sprint still recovers while exhausted")
	stamina.update(0.5, false, false)
	_check(stamina.exhausted, "Sprint remains locked below 25 percent")
	stamina.update(0.5, true, true)
	_check(not stamina.exhausted and stamina.current == 30, "25 percent recovery releases lockout")
	stamina.update(100, false, false)
	_check(stamina.current == stamina.max_stamina, "Recovery never exceeds maximum")
	stamina.update(10, true, false)
	_check(stamina.current == stamina.max_stamina, "Sprint toggle while idle must not drain")
	stamina.update(-1, true, true)
	_check(stamina.current == stamina.max_stamina, "Negative delta cannot create or drain stamina")
	var distance := stamina.sprint_distance_in(10, 120, 200)
	_check(distance > 700 and distance < 2000, "Travel preview includes exhaustion pacing")
	_check(stamina.current == 100 and not stamina.exhausted, "Travel planning cannot spend stamina")
	print("[PASS] Drain, recovery, lockout threshold, caps, and idle behavior")
	var movement := PlayerMovementController.new()
	movement.is_running = true
	var velocity := Vector2.ZERO
	for frame in range(245): velocity = movement.calculate_velocity(velocity, Vector2.RIGHT, 1.0 / 60.0)
	_check(movement.stamina.exhausted and velocity.length() <= 70.01, "Player velocity clamps immediately when exhausted")
	_check(not movement.is_running, "Exhausted player reports no effective sprint")
	movement.toggle_running() # Cancel the original request while exhausted.
	for frame in range(120): velocity = movement.calculate_velocity(velocity, Vector2.ZERO, 1.0 / 60.0)
	_check(not movement.stamina.exhausted and not movement.is_running, "Cancelling sprint does not re-enable it after recovery")
	movement.is_running = true
	velocity = movement.calculate_velocity(velocity, Vector2.RIGHT, 0.5)
	_check(velocity.x > movement.speed, "Recovered player can sprint again")
	print("[PASS] Player slowdown, sprint intent cancellation, and recovery")
	var navigator := PlaymateSteeringNavigator.new()
	navigator.move_to(Vector2(10000, 0), true)
	velocity = Vector2.ZERO
	var position := Vector2.ZERO
	for frame in range(245):
		var result := navigator.process_navigation(position, velocity, 1.0 / 60.0)
		velocity = result.velocity
		position += velocity / 60.0
	_check(navigator.stamina.exhausted and velocity.length() <= 70.01, "NPCs use the same exhaustion speed cap")
	_check(not navigator.is_sprinting, "NPC animation and footstep state stop sprinting when exhausted")
	navigator.stop_movement()
	for frame in range(120): velocity = navigator.apply_friction(velocity, 1.0 / 60.0)
	_check(not navigator.stamina.exhausted and navigator.stamina.current >= 25, "Idle NPCs regenerate stamina")
	print("[PASS] NPC navigation pacing and idle regeneration")
	var map := load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate() as Node2D
	root.add_child(map)
	var player: Player = map.get_node("Player")
	player.set_physics_process(false)
	var meter := map.get_node("DayNightHUD/StaminaMeter") as Control
	await process_frame
	_check(meter.anchor_right == 1.0 and meter.position.y == 18.0 and meter.has_node("Frame") and meter.has_node("Icon"), "Stamina has a framed icon at the top-right")
	_check(not meter.visible and meter.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Full meter hides without blocking touch")
	player.movement_ctrl.stamina.current = 50
	for frame in range(25): await process_frame
	_check(meter.visible and meter.modulate.a > 0, "Partially depleted meter appears")
	_check(meter.get_node("Percent").text == "50%", "Stamina percentage matches bar")
	_check(is_equal_approx(meter.get_node("Bar").value, 50), "Meter represents player stamina")
	player.movement_ctrl.stamina.reset()
	player.set_running_mode(true)
	var buttons: ActionButtons = map.get_node("DayNightHUD/ActionButtons")
	_check(buttons.run_button.is_active, "Run HUD reflects the sprint request")
	for frame in range(245): player._apply_movement(Vector2.RIGHT, 1.0 / 60.0)
	_check(not player.is_running and not buttons.run_button.is_active, "Exhaustion synchronizes the run HUD")
	await process_frame
	await process_frame
	_check(meter.get_node("Caption").text == "Pagod", "Exhaustion has a readable HUD cue")
	var cycle: DayNightCycle = map.get_node("DayNightCycle")
	cycle.is_paused = true
	cycle.set_time(cycle.curfew_hour)
	var kid: Playmate = map.get_node("Playmates/Junjun")
	kid.navigator.stamina.current = 0
	kid.navigator.stamina.exhausted = true
	var outing = map.get_node("CurfewOuting")
	player.global_position = outing.home.get_front_door_position()
	player.interact()
	_check(player.movement_ctrl.stamina.current == 100 and not player.movement_ctrl.stamina.exhausted, "Resting at home restores stamina")
	_check(kid.navigator.stamina.current == 100 and not kid.navigator.stamina.exhausted, "Home rest restores NPC stamina too")
	for frame in range(30): meter._process(1.0 / 60.0)
	_check(not meter.visible, "Full meter fades away again")
	map.free()
	print("[PASS] HUD visibility, exhaustion feedback, touch passthrough, and home rest")
	if failures == 0: print("ALL STAMINA TESTS PASSED")
	quit(1 if failures else 0)

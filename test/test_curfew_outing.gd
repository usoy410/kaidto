extends SceneTree

## Integration coverage for patrol physics, cover, curfew, and both outing outcomes.
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var map := load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate() as Node2D
	root.add_child(map)
	var tanod: TanodPatrol = map.get_node("Tanod")
	var cycle: DayNightCycle = map.get_node("DayNightCycle")
	var player: Player = map.get_node("Player")
	var outing = map.get_node("CurfewOuting")
	var match_node: TaguanMatchCoordinator = map.get_node("TaguanMatchCoordinator")
	cycle.is_paused = true
	player.set_physics_process(false)
	await physics_frame
	await physics_frame
	_check(tanod.state == TanodPatrol.State.OFF_DUTY and not tanod.visible, "No patrol during daytime")
	_check(tanod.collision_layer == 0, "Invisible off-duty patrol cannot trigger prop fading")
	cycle.set_time(18.0)
	outing._physics_process(0.0)
	_check(cycle.is_night() and tanod.state == TanodPatrol.State.OFF_DUTY, "6 PM allows Taguan without enforcement")
	cycle.set_time(20.5)
	outing._physics_process(0.0)
	_check(tanod.state == TanodPatrol.State.OFF_DUTY, "Warning does not start patrol early")
	cycle.set_time(21.0)
	player.is_hidden = true
	var visited: Dictionary = {}
	var returned_to_start := false
	# Run a complete physical route with the real map's props and perimeter.
	for i in range(1300):
		await physics_frame
		visited[tanod.waypoint] = true
		if i > 300 and tanod.position.distance_to(tanod.route[0]) < 12.0:
			returned_to_start = true
	_check(visited.size() == tanod.route.size(), "Patrol must reach every configured leg")
	_check(returned_to_start, "Patrol must complete a full circuit")
	_check(tanod.state == TanodPatrol.State.PATROL, "Concealed player must not trigger pursuit")
	_check(tanod.collision_layer == 2, "On-duty patrol participates in character detection")
	print("[PASS] Curfew starts a moving patrol; all route legs traversed")
	# Freeze autonomous updates to make sight/capture scenarios deterministic.
	tanod.set_physics_process(false)
	tanod.global_position = Vector2(750, 600)
	player.global_position = Vector2(820, 600)
	player.is_hidden = false
	tanod.vision.align_to_vector(Vector2.RIGHT)
	await physics_frame
	_check(tanod.vision.can_see_target(player), "Player ahead must be visible")
	tanod._physics_process(1.0 / 60.0)
	_check(tanod.state == TanodPatrol.State.CHASE, "Visible player triggers chase")
	player.global_position = tanod.global_position + Vector2(-70, 0)
	_check(not tanod.vision.can_see_target(player), "Player behind cone must not be visible")
	player.global_position = Vector2(820, 600)
	player.is_hidden = true
	_check(not tanod.vision.can_see_target(player), "Bush concealment protects player")
	tanod._physics_process(2.1)
	_check(tanod.state == TanodPatrol.State.PATROL, "Losing sight returns patrol to its route")
	player.is_hidden = false
	var wall := StaticBody2D.new()
	wall.position = Vector2(785, 600)
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(10, 100)
	collider.shape = rectangle
	wall.add_child(collider)
	map.add_child(wall)
	tanod.global_position = Vector2(750, 600)
	tanod.vision.align_to_vector(Vector2.RIGHT)
	await physics_frame
	await physics_frame
	_check(not tanod.vision.can_see_target(player), "Solid geometry blocks Tanod sight")
	wall.free()
	print("[PASS] Pursuit respects field of view, concealment, cover, and sight loss")
	# Safe homecoming cancels pending selection callbacks and advances only one day.
	var base := map.get_node("Props/TaguanBaseSpot1") as Area2D
	match_node.start_maiba_taya_selection(base, [player])
	outing._physics_process(0.0)
	_check(tanod.state == TanodPatrol.State.OFF_DUTY, "Selection overlay must pause patrol")
	# Single candidate resolves deterministically and schedules the delayed match.
	match_node._resolve_maiba_round_with_choices(0)
	var day := cycle.current_day
	player.global_position = outing.home.get_front_door_position()
	player.interact()
	_check(cycle.current_day == day + 1 and is_equal_approx(cycle.current_hour, 13.0), "Evening homecoming advances to next afternoon")
	_check(match_node.phase == TaguanMatchCoordinator.MatchPhase.IDLE, "Homecoming cancels selection")
	await create_timer(3.0).timeout
	_check(tanod.collision_layer == 0, "Homecoming removes the hidden patrol from overlap detection")
	_check(match_node.phase == TaguanMatchCoordinator.MatchPhase.IDLE, "Cancelled selection cannot restart from a timer")
	print("[PASS] Home interaction ends outing and clears selection")
	# Contact capture during a player-seeker countdown restores screen and controls.
	cycle.set_time(1.0)
	match_node.start_match(base, player, [player, map.get_node("Playmates/Junjun")])
	_check(cycle.ambient_color_override.a > 0.0, "Fixture should close player-seeker eyes")
	tanod.set_on_duty(true)
	tanod.global_position = Vector2(750, 600)
	player.global_position = Vector2(765, 600)
	tanod.vision.align_to_vector(Vector2.RIGHT)
	var outcomes: Array[bool] = []
	outing.outing_ended.connect(func(caught: bool): outcomes.append(caught))
	day = cycle.current_day
	await physics_frame
	tanod._physics_process(1.0 / 60.0)
	_check(outcomes == [true], "Contact capture must emit exactly one caught outcome")
	_check(cycle.current_day == day, "After-midnight return must not skip an extra day")
	_check(is_equal_approx(cycle.current_hour, 13.0), "Capture resumes next afternoon")
	_check(cycle.ambient_color_override.a == 0.0, "Capture restores night override")
	_check(match_node.phase == TaguanMatchCoordinator.MatchPhase.IDLE, "Capture cancels Taguan")
	_check(not match_node.hud.visible and not match_node.maiba_hud.visible, "Capture dismisses minigame overlays")
	_check(player.global_position.distance_to(outing.home.get_front_door_position()) < 1, "Capture escorts player home")
	_check(tanod.state == TanodPatrol.State.OFF_DUTY, "Capture ends patrol")
	cycle.set_time(5.0)
	outing._physics_process(0.0)
	_check(tanod.state == TanodPatrol.State.OFF_DUTY, "Patrol is off duty at dawn")
	print("[PASS] Capture ends outing, resets Taguan and lighting, and handles midnight")
	map.free()
	if failures == 0: print("ALL CURFEW OUTING TESTS PASSED")
	quit(1 if failures else 0)

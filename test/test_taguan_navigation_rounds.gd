extends SceneTree

## Every map base: all four playmates hide and return through real collisions.
var failures := 0
var abandoned := 0
var stuck := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	seed(410)
	var map := load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate() as Node2D
	root.add_child(map)
	current_scene = map
	var cycle: DayNightCycle = map.get_node("DayNightCycle")
	cycle.is_paused = true
	var coord: TaguanMatchCoordinator = map.get_node("TaguanMatchCoordinator")
	var player: Player = map.get_node("Player")
	player.set_physics_process(false)
	# Counting keeps the seeker at base; move them away as soon as seeking begins.
	coord.seeking_started.connect(func(): player.global_position = Vector2(5000, 5000), CONNECT_DEFERRED)
	var kids: Array[Node2D] = []
	for kid in map.get_node("Playmates").get_children():
		kids.append(kid)
		kid.stuck_detected.connect(func(_pos, _normal): stuck += 1)
		kid.stuck_abandoned.connect(func(): abandoned += 1)
		kid.get_node("PlaymateWanderController").set_physics_process(false)
	var roster: Array[Node2D] = [player]
	roster.append_array(kids)
	await physics_frame
	await physics_frame
	for spot_name in ["TaguanBaseSpot1", "TaguanBaseSpot2", "TaguanBaseSpot3", "TaguanBaseSpot5", "TaguanBaseSpot6", "TaguanBaseSpot7", "TaguanBaseSpot8", "TaguanBaseSpot9"]:
		var base := map.get_node("Props/" + spot_name) as Area2D
		coord.counting_duration = 15
		coord.start_match(base, player, roster)
		_check(coord.hiding_planner.assigned_spots.size() == kids.size(), "All four kids need a reachable hiding assignment")
		for i in range(kids.size()):
			for j in range(i):
				if coord.hiding_planner.assigned_spots.has(kids[i]) and coord.hiding_planner.assigned_spots.has(kids[j]):
					_check(coord.hiding_planner.assigned_spots[kids[i]].distance_to(coord.hiding_planner.assigned_spots[kids[j]]) >= 56, "Hiding assignments must remain spaced")
		var all_hidden := false
		for frame in range(900):
			await physics_frame
			all_hidden = kids.all(func(kid): return kid.taguan_state == Playmate.TaguanState.HIDDEN)
			if all_hidden: break
		_check(all_hidden, "Every kid must physically reach hiding cover at " + spot_name)
		for frame in range(900):
			if coord.phase == TaguanMatchCoordinator.MatchPhase.SEEKING: break
			await physics_frame
		_check(coord.phase == TaguanMatchCoordinator.MatchPhase.SEEKING, "Normal countdown must start seeking")
		player.global_position = Vector2(5000, 5000)
		for kid in kids:
			kid.taguan_state = Playmate.TaguanState.RUNNING_TO_BASE
			kid.move_to(base.global_position + Vector2(0, 28), true)
		for frame in range(1800):
			await physics_frame
			if coord.phase == TaguanMatchCoordinator.MatchPhase.ROUND_OVER: break
		_check(coord.phase == TaguanMatchCoordinator.MatchPhase.ROUND_OVER, "Return-to-base race must finish at " + spot_name)
		_check(coord.saved_hiders.size() == kids.size() and coord.caught_hiders.is_empty(), "Four returning kids must save themselves at " + spot_name)
		print("[PASS] Four playmates hide and return through world collisions at ", spot_name)
		coord.cancel_match()
	_check(abandoned == 0 and stuck == 0, "Reachable match routes must not hit stuck watchdogs or abandonment")
	print("Navigation diagnostics: stuck=", stuck, " abandoned=", abandoned)
	map.free()
	if failures == 0: print("ALL MULTI-ROUND TAGUAN NAVIGATION TESTS PASSED")
	quit(1 if failures else 0)

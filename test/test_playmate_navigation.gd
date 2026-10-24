extends SceneTree

## Physics regressions: obstacle detours, stable goals, and genuine hiding arrivals.
var failures := 0
var abandoned := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	seed(5)
	var world := Node2D.new()
	root.add_child(world)
	var npc: Playmate = load("res://scenes/characters/npc/playmate.tscn").instantiate()
	world.add_child(npc)
	npc.get_node("PlaymateWanderController").set_physics_process(false)
	npc.stuck_abandoned.connect(func(): abandoned += 1)
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(60, 200)
	collision.shape = rectangle
	wall.add_child(collision)
	wall.position = Vector2(120, 0)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	for direction in [1.0, -1.0]:
		var goal := Vector2(240, 0) if direction > 0 else Vector2.ZERO
		npc.move_to(goal, true)
		for step in range(900):
			# Repeated callers must not erase the route or reset watchdog progress.
			npc.move_to(goal, true)
			await physics_frame
			if not npc.has_target: break
		_check(npc.position.distance_to(goal) <= 11.0, "NPC must walk around the wall in either direction")
	_check(abandoned == 0, "Reachable detours must not trigger abandonment")
	print("[PASS] Wide obstacle detours complete in both directions with stable repeated goals")
	var candidates: Array[Vector2] = [Vector2(120, 0), Vector2(240, 0), Vector2(240, 0)]
	var reserved := {world: Vector2(240, 0)}
	var chosen = TaguanSpotSelector.choose(npc, candidates, reserved, Vector2.ZERO, self)
	_check(chosen != null, "Selector must find a safe fallback")
	if chosen != null:
		_check(chosen.distance_to(Vector2(240, 0)) >= TaguanSpotSelector.SPACING, "Reserved hiding spot must not be reused")
		_check(PlaymatePathPlanner.is_walkable(chosen, world.get_world_2d().direct_space_state), "Selected spot needs body clearance")
	npc.taguan_state = Playmate.TaguanState.HIDING
	npc.stop_movement()
	var planner := TaguanHidingPlanner.new()
	planner.assigned_spots[npc] = Vector2(500, 500)
	planner.process_hiders_arrival([npc], Vector2.ZERO)
	_check(npc.taguan_state == Playmate.TaguanState.HIDING, "An abandoned route is not a successful hiding arrival")
	print("[PASS] Crowded/solid destinations are rejected and failed routes cannot fake arrival")
	# A completely enclosed target must fail honestly, without perpetual running.
	wall.position = Vector2(120, 0)
	rectangle.size = Vector2(120, 200)
	await physics_frame
	await physics_frame
	var blocked := Vector2(120, 0)
	_check(not PlaymatePathPlanner.is_walkable(blocked, world.get_world_2d().direct_space_state), "Fixture destination must be inside a solid collider")
	npc.move_to(blocked)
	for frame in range(10):
		await physics_frame
		if not npc.has_target: break
	_check(not npc.has_target, "Solid destination must stop movement instead of running in place")
	world.free()
	print("[PASS] Unreachable destination stops cleanly")
	if failures == 0: print("ALL PLAYMATE NAVIGATION TESTS PASSED")
	quit(1 if failures else 0)

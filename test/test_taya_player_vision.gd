extends SceneTree

## Real scene rendering flags and physics rays must agree with gameplay spotting.
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _freeze(node: Node) -> void:
	node.set_physics_process(false)
	for child in node.get_children(): _freeze(child)


func _run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var player: Player = load("res://scenes/characters/player/player.tscn").instantiate()
	var npc: Playmate = load("res://scenes/characters/npc/playmate.tscn").instantiate()
	world.add_child(player)
	world.add_child(npc)
	var coord: TaguanMatchCoordinator = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn").instantiate()
	world.add_child(coord)
	_freeze(world)
	var base := Area2D.new()
	world.add_child(base)
	coord.start_match(base, player, [player, npc])
	player.position = Vector2.ZERO
	npc.position = Vector2(160, 0)
	_check(not npc.visible and not npc.get_node("Nametag").is_visible_in_tree(), "Counting hides hider and nametag")
	_check(npc.has_target, "Masked hiders retain their AI destination")
	npc.stop_movement() # Hold a standing pose for the beam-range checks.
	coord._begin_seeking_phase()
	_check(not npc.visible, "No flashlight means no distant hider")
	player.set_flashlight_on(true)
	player.facing_direction = Direction8.FacingDirection.EAST
	player._update_flashlight_transform(0.0, true)
	coord._update_hider_visibility()
	_check(npc.visible and npc.modulate.a < 1.0, "Beam reveal starts a fade")
	await create_timer(0.2).timeout
	_check(is_equal_approx(npc.modulate.a, 1.0), "Beam reveal finishes smoothly")
	_check(coord.seeker_ai.check_player_seeker_sight(player, [npc], [], []) == npc, "Visible hider is detectable")
	_check(FootstepSpawner.can_player_see_target(player, npc), "Sound cues agree with beam visibility")
	npc.taguan_state = Playmate.TaguanState.HIDDEN
	coord._update_hider_visibility()
	_check(not npc.visible, "Crouching keeps the hider outside the shortened beam range")
	npc.taguan_state = Playmate.TaguanState.HIDING
	print("[PASS] Counting concealment, smooth beam reveal, and spotting agree")
	player.facing_direction = Direction8.FacingDirection.WEST
	player._update_flashlight_transform(0.0, true)
	coord._update_hider_visibility()
	_check(not npc.visible, "Turning away conceals immediately")
	_check(coord.seeker_ai.check_player_seeker_sight(player, [npc], [], []) == null, "Out-of-view hider is not spotted")
	_check(not FootstepSpawner.can_player_see_target(player, npc), "Unseen hider can produce sound cues")
	npc.position = Vector2(30, 0)
	player.set_flashlight_on(false)
	coord._update_hider_visibility()
	_check(npc.visible, "Nearby hiders appear regardless of facing and beam power")
	npc.position = Vector2(160, 0)
	player.set_flashlight_on(true)
	player.equip_flashlight(false)
	coord._update_hider_visibility()
	_check(not npc.visible, "Unequipped flashlight cannot reveal a distant hider")
	player.equip_flashlight(true)
	player.facing_direction = Direction8.FacingDirection.EAST
	player._update_flashlight_transform(0.0, true)
	npc.position = Vector2(260, 0)
	coord._update_hider_visibility()
	_check(not npc.visible, "Beam has a finite range")
	print("[PASS] Facing, nearby radius, equipment state, and beam range")
	npc.position = Vector2(160, 0)
	var wall := StaticBody2D.new()
	wall.position = Vector2(20, 0)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8, 100)
	collision.shape = shape
	wall.add_child(collision)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	coord._update_hider_visibility()
	_check(not npc.visible, "Solid cover blocks beam")
	npc.position = Vector2(35, 0)
	coord._update_hider_visibility()
	_check(not npc.visible, "Solid cover blocks proximity vision too")
	coord.tag_hider_directly(npc)
	_check(coord.caught_hiders.is_empty(), "No contact tags through solid cover")
	coord._on_taya_spotted_target(npc)
	_check(coord.spotted_hiders.is_empty(), "Panic cannot announce a hider through solid cover")
	wall.free()
	var bush: HidingBush = load("res://scenes/objects/bushes/hiding_bush.tscn").instantiate()
	bush.position = Vector2(160, 34)
	world.add_child(bush)
	npc.position = Vector2(164, 0)
	await physics_frame
	await physics_frame
	coord._update_hider_visibility()
	_check(npc.is_hidden and not npc.visible, "Flashlight cannot expose bush occupant")
	player.position = Vector2(120, 0)
	await physics_frame
	await physics_frame
	coord._update_hider_visibility()
	_check(player.is_hidden and npc.visible, "Entering the same bush reveals occupant")
	print("[PASS] Physics cover, blocked tags, and shared-bush searching")
	coord._conclude_round()
	_check(npc.visible and is_equal_approx(npc.modulate.a, 1.0), "Round conclusion restores hider")
	coord.start_match(base, player, [player, npc])
	coord.cancel_match()
	_check(npc.visible and is_equal_approx(npc.modulate.a, 1.0), "Cancellation restores hider")
	coord.start_match(base, npc, [npc, player])
	coord._begin_seeking_phase()
	_check(npc.visible and player.visible, "Player-hider rounds do not mask participants")
	coord.cancel_match()
	coord.start_match(base, player, [player, npc])
	coord.free()
	_check(npc.visible, "Removing coordinator restores exploration visibility")
	world.free()
	print("[PASS] Conclusion, cancellation, role changes, and scene cleanup")
	if failures == 0: print("ALL PLAYER TAYA VISION TESTS PASSED")
	quit(1 if failures else 0)

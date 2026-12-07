extends SceneTree

## Input, actual physics concealment, emitted sound, and seeker investigation.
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
	current_scene = map
	map.get_node("DayNightCycle").is_paused = true
	var player: Player = map.get_node("Player")
	player.set_physics_process(false)
	var taya: Playmate = map.get_node("Playmates/Junjun")
	taya.set_physics_process(false)
	taya.get_node("PlaymateWanderController").set_physics_process(false)
	var coord: TaguanMatchCoordinator = map.get_node("TaguanMatchCoordinator")
	coord.set_physics_process(false)
	var base := map.get_node("Props/TaguanBaseSpot1") as Area2D
	coord.start_match(base, taya, [taya, player])
	coord._begin_seeking_phase()
	# Use clear east-barrio terrain for deterministic sight and hearing checks.
	taya.global_position = Vector2(750, 600)
	player.global_position = Vector2(750, 760)
	taya.facing_direction = Direction8.FacingDirection.SOUTH
	taya.vision_cone.align_to_direction(taya.facing_direction)
	await physics_frame
	await physics_frame
	_check(taya.vision_cone.can_see_target(player), "Standing target within 220 pixels is visible")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_CTRL
	key.pressed = true
	player.get_node("PlayerStealth")._unhandled_input(key)
	_check(player.movement_ctrl.is_crouching, "Ctrl toggles crouch")
	player.set_running_mode(true)
	player.velocity = Vector2(0, 200)
	player._apply_movement(Vector2.DOWN, 1.0 / 60.0)
	_check(is_equal_approx(player.velocity.length(), player.speed * 0.5), "Crouch halves walking speed and overrides sprint")
	_check(player.movement_ctrl.stamina.current == 100, "Crouch overrides sprint drain")
	_check(not taya.vision_cone.can_see_target(player), "Crouch reduces sight range by 40 percent")
	player.global_position = Vector2(750, 710)
	_check(taya.vision_cone.can_see_target(player), "Close crouching target is still visible")
	var spawner := FootstepSpawner.new()
	spawner.process_steps(player, true, Vector2.DOWN)
	player.global_position += Vector2(0, 40)
	spawner.process_steps(player, true, Vector2.DOWN)
	_check(get_nodes_in_group("footstep_cues").is_empty(), "Crouching never emits footstep noise")
	_check(get_nodes_in_group("sprint_noise_pulses").is_empty(), "Crouching cannot emit sprint rings")
	var button := map.get_node("DayNightHUD/CrouchButton") as ActionButton
	button.pressed.emit()
	await process_frame
	_check(not player.movement_ctrl.is_crouching and not button.button_pressed, "Touch button shares crouch state with keyboard")
	print("[PASS] Ctrl/touch crouch, half speed, reduced detection, and silence")
	player.global_position = Vector2(750, 650)
	spawner.process_steps(player, false, Vector2.DOWN)
	player.global_position += Vector2(0, 30)
	spawner.process_steps(player, true, Vector2.DOWN)
	var cues := get_nodes_in_group("footstep_cues")
	_check(not cues.is_empty() and get_nodes_in_group("sprint_noise_pulses").size() == 1, "Sprint emits noise and an expanding ring")
	if not cues.is_empty():
		var cue: Node2D = cues.back()
		_check(cue.hearing_radius == 120, "Sprint hearing radius is 120 pixels")
		var origin := cue.global_position
		player.global_position = Vector2(1100, 900) # Leave the sound behind.
		taya.facing_direction = Direction8.FacingDirection.NORTH
		taya.vision_cone.align_to_direction(taya.facing_direction)
		coord.seeker_ai.reset()
		var spotted := coord.seeker_ai.check_sight_and_sound(taya, [player], [], [])
		_check(spotted == null and taya.target_position.is_equal_approx(origin), "Seeker investigates sound origin without tracking unseen runner")
		_check(taya.interactor.dialogue_badge.text == "%s:\nMay narinig ako!" % taya.playmate_name, "Seeker announces heard noise")
		taya.global_position = Vector2(500, 500)
		coord.seeker_ai.reset()
		taya.stop_movement()
		coord.seeker_ai.check_sight_and_sound(taya, [player], [], [])
		_check(not taya.has_target, "Distant seeker cannot hear sprint noise")
	print("[PASS] Sprint rings, bounded earshot, static origin, and investigation dialogue")
	var bush: HidingBush = load("res://scenes/objects/bushes/hiding_bush.tscn").instantiate()
	bush.position = Vector2(850, 634)
	map.add_child(bush)
	base.global_position = Vector2(800, 600)
	player.global_position = Vector2(850, 600)
	await physics_frame
	await physics_frame
	_check(not player.is_hidden, "Hider cannot conceal within 150 pixels of base")
	base.global_position = Vector2(600, 600)
	await physics_frame
	await physics_frame
	_check(player.is_hidden, "Bush eligibility updates when the active base changes")
	var candidate: Array[Vector2] = [base.global_position + Vector2(110, 0)]
	var point = TaguanSpotSelector.choose(taya, candidate, {}, base.global_position, self)
	_check(point != null and point.distance_to(base.global_position) >= 150, "NPC hiding fallback enforces base distance")
	map.free()
	print("[PASS] Player bush eligibility and NPC hiding spots enforce 150-pixel exclusion")
	if failures == 0: print("ALL CROUCH AND SOUND CUE TESTS PASSED")
	quit(1 if failures else 0)

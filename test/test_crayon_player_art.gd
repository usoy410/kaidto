extends SceneTree

## Exercise actual player visuals while ensuring the art swap preserves movement.
func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var player: Player = load("res://scenes/characters/player/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var frames := player.animated_sprite.sprite_frames
	for prefix in ["north", "south", "east", "west"]:
		for pose in ["idle", "walk", "crouch", "crouch_walk"]:
			var animation: String = prefix + "_" + pose
			assert(frames.has_animation(animation), "Missing " + animation)
			assert(frames.get_frame_count(animation) == (4 if pose in ["walk", "crouch_walk"] else 1))
			for index in frames.get_frame_count(animation):
				var image := frames.get_frame_texture(animation, index).get_image()
				assert(image.get_size() == Vector2i(128, 128))
				assert(image.get_pixel(0, 0).a == 0.0, "Sprite must be transparent")
				var bounds := image.get_used_rect()
				assert(bounds.end.y == 116, "Feet must share the ground anchor")
	print("PASS: four complete animation sets, transparent 128px frames and aligned feet")
	var animator := player.animator_ctrl
	for direction in range(8):
		for moving in [false, true]:
			var name := animator.resolve_animation_name(direction, moving)
			assert(frames.has_animation(name), "Every movement octant needs artwork")
		assert(animator.resolve_animation_name(direction, true, true).ends_with("_crouch_walk"))
	assert(animator.resolve_animation_name(Direction8.FacingDirection.EAST, true) == "east_walk")
	for repeat in 20:
		assert(animator.resolve_animation_name(Direction8.FacingDirection.SOUTH_EAST, true) == "east_walk")
	assert(animator.resolve_animation_name(Direction8.FacingDirection.SOUTH, true) == "south_walk")
	assert(animator.resolve_animation_name(Direction8.FacingDirection.SOUTH_EAST, true) == "south_walk")
	print("PASS: all eight movement octants resolve; diagonal ties keep adjacent facing")
	player.facing_direction = Direction8.FacingDirection.EAST
	player.movement_ctrl.is_crouching = true
	player._update_animation(true)
	assert(player.animated_sprite.animation == "east_crouch_walk")
	player.movement_ctrl.is_crouching = false
	player.is_running = true
	player._update_animation(true)
	assert(player.animated_sprite.animation == "east_walk")
	assert(is_equal_approx(player.animated_sprite.speed_scale, player.sprint_speed / player.speed))
	player.is_running = false
	var movement := player.movement_ctrl
	movement.touch_movement_vector = Vector2(0.7, 0.4)
	var input := movement.get_movement_input()
	assert(input.is_equal_approx(Vector2(0.7, 0.4)), "Analog diagonals must remain free")
	var velocity := movement.calculate_velocity(Vector2.ZERO, input, 1.0)
	assert(velocity.x > 0 and velocity.y > 0)
	assert(is_equal_approx(velocity.x / velocity.y, 0.7 / 0.4))
	print("PASS: crouch, sprint playback and free analog diagonal motion")
	player.queue_free()
	await process_frame
	print("ALL CRAYON ART TESTS PASSED")
	quit()

extends SceneTree

func _init(): call_deferred("run")

func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	for kid in map.get_node("Playmates").get_children():
		kid.wander_controller.set_physics_process(false)
		kid.set_physics_process(false)
		kid.taguan_state = Playmate.TaguanState.HIDDEN
		kid.velocity = Vector2.ZERO
		for direction in range(8):
			kid.facing_direction = direction
			kid._update_animation()
			assert(String(kid.animated_sprite.animation).ends_with("_crouch"))
			kid.velocity = Vector2(30, 20)
			kid._update_animation()
			assert(String(kid.animated_sprite.animation).ends_with("_crouch_walk"))
			kid.velocity = Vector2.ZERO
		for direction in ["north", "south", "east", "west"]:
			var frames: SpriteFrames = kid.animated_sprite.sprite_frames
			assert(frames.get_frame_count(direction + "_crouch_walk") == 4)
			for index in 4:
				var img = frames.get_frame_texture(direction + "_crouch_walk", index).get_image()
				assert(img.get_size() == Vector2i(128,128))
				assert(img.get_used_rect().end.y == 116, "Crouch feet stay anchored")
		kid.move_to(kid.global_position + Vector2(200,0), false)
		assert(kid.is_crouching and StealthRules.is_crouching(kid))
		var nav = kid.navigator
		var energy = nav.stamina.current
		var step = nav.process_navigation(kid.global_position, Vector2(200,0), 0.1)
		assert(step.velocity.length() <= kid.walk_speed * 0.5 + 0.01, "Crouched reposition caps speed")
		assert(nav.stamina.current >= energy and not kid.is_sprinting, "Crouch does not consume sprint stamina")
		assert(StealthRules.detection_distance(kid, 100) == 60, "NPC crouch shares stealth range reduction")
		kid.move_to(kid.global_position + Vector2(200,0), true)
		assert(kid.taguan_state == Playmate.TaguanState.RUNNING_TO_BASE and not kid.is_crouching)
		assert(kid.is_sprinting, "Escape restores standing sprint")
		kid.taguan_state = Playmate.TaguanState.HIDING
		kid.move_to(kid.global_position + Vector2(60,0), true)
		assert(kid.is_crouching, "Last approach into cover is crouched")
		kid.taguan_state = Playmate.TaguanState.IDLE
		assert(not kid.is_crouching, "Canceled match restores standing")
	map.free()
	print("ALL CHARACTER CROUCH TESTS PASSED")
	quit()

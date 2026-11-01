extends SceneTree
func _init(): call_deferred("run")
func run():
	var tanod: TanodPatrol = load("res://scenes/characters/tanod/tanod.tscn").instantiate()
	root.add_child(tanod)
	var frames := tanod.sprite.sprite_frames
	assert(frames.resource_path.ends_with("tanod_crayon_sprite_frames.tres"))
	assert(frames.get_meta("four_facing"))
	assert(tanod.sprite.modulate == Color.WHITE, "Original crayon colors, no old blue tint")
	for facing in ["south", "west", "east", "north"]:
		for suffix in ["idle", "walk"]:
			var name: String = facing + "_" + suffix
			assert(frames.has_animation(name))
			for i in frames.get_frame_count(name):
				var tex := frames.get_frame_texture(name, i)
				assert(tex.get_size() == Vector2(96, 128))
				var image := tex.get_image()
				if image.is_compressed(): image.decompress()
				var box := image.get_used_rect()
				assert(box.position.x > 0 and box.position.y > 0 and box.end.x < 96 and box.end.y < 128, "Cap, hands and feet fit inside each frame")
	tanod.set_on_duty(true)
	assert(tanod.visible)
	tanod.set_on_duty(false)
	assert(not tanod.visible)
	tanod.queue_free()
	await process_frame
	print("ALL CRAYON TANOD TESTS PASSED")
	quit()

extends SceneTree
func _init(): call_deferred("capture")
func capture():
	root.size = Vector2i(1080,720)
	RenderingServer.set_default_clear_color(Color("efe2c9"))
	var world := Node2D.new()
	root.add_child(world)
	var actors: Array[AnimatedSprite2D] = []
	for row in 3:
		var character: String = ["aling_nena", "mang_bert", "yard_chicken"][row]
		for col in (3 if row == 2 else 4):
			var sprite := AnimatedSprite2D.new()
			sprite.sprite_frames = load("res://scenes/characters/common/" + character + "_animated_frames.tres")
			sprite.position = Vector2(180 + col * 240,160 + row * 230)
			sprite.scale = Vector2(1.7,1.7) if row < 2 else Vector2(3,3)
			world.add_child(sprite)
			var pose: String = ["east_walk","east_peck","east_rest"][col] if row == 2 else ["south_walk","west_walk","east_walk","north_walk"][col]
			sprite.play(pose)
			actors.append(sprite)
			var label := Label.new()
			label.position = sprite.position + Vector2(-95,110 if row < 2 else 65)
			label.text = character.replace("_"," ").capitalize() + " · " + pose.trim_suffix("_walk").trim_prefix("east_").capitalize()
			label.add_theme_color_override("font_color",Color("513726"))
			world.add_child(label)
	DirAccess.make_dir_recursive_absolute("/tmp/resident-preview")
	for frame in 24:
		# Deterministic native SpriteFrames playback, sampled at 12 fps.
		for sprite in actors:
			var frames := sprite.sprite_frames
			sprite.pause()
			sprite.frame = int(frame / 12.0 * frames.get_animation_speed(sprite.animation)) % frames.get_frame_count(sprite.animation)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/resident-preview/%02d.png" % frame)
	world.free()
	quit()

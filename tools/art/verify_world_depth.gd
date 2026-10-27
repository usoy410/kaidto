extends SceneTree

## Native renderer regression: compare opaque character pixels with/without a house.
## Run with a graphical Godot display, not --headless; also refreshes the gallery.
var map
var camera: Camera2D
func _init():
	if DisplayServer.get_name() == "headless":
		push_error("Depth verification needs a graphical renderer, not --headless")
		quit(2)
		return
	call_deferred("capture")
## Wait for overlaps, fades and draw submission before reading pixels.
func settle():
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
func shot(path): root.get_texture().get_image().save_png(path)
## Front pixels must stay visible; back pixels must be covered by the roof.
func capture():
	root.size = Vector2i(1080, 720)
	map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	map.get_node("DayNightCycle").is_paused = true
	var player = map.get_node("Player")
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	for kid in get_nodes_in_group("playmates"):
		kid.set_physics_process(false)
		kid.get_node("PlaymateWanderController").set_physics_process(false)
	camera = Camera2D.new()
	map.add_child(camera)
	camera.make_current()
	camera.position = Vector2(128, -40)
	camera.zoom = Vector2.ONE * 0.34
	map.get_node("DayNightHUD").visible = false
	await settle()
	shot("res://docs/art/crayon/compact_village_overview.png")
	camera.zoom = Vector2.ONE
	for house_name in ["House", "House2", "House3", "House4"]:
		var house = map.get_node(house_name)
		camera.position = house.global_position + Vector2(0, -160)
		var kid = map.get_node("Playmates/Junjun")
		house.occlusion_area.monitoring = false
		await settle()
		house.sprite.modulate.a = 1.0
		for actor in [kid, player]:
			var sprite: AnimatedSprite2D = actor.get_node("AnimatedSprite2D")
			sprite.animation = "south_idle"
			sprite.frame = 0
			sprite.pause()
			for behind in [false, true]:
				actor.global_position = house.global_position + (Vector2(0, -220) if behind else house.door_offset + Vector2(0, 4))
				house.sprite.visible = false
				await settle()
				var reference = root.get_texture().get_image()
				house.sprite.visible = true
				await settle()
				var rendered = root.get_texture().get_image()
				var source = sprite.sprite_frames.get_frame_texture(sprite.animation, 0).get_image()
				var total := 0
				var same := 0
				for y in source.get_height():
					for x in source.get_width():
						if source.get_pixel(x, y).a < 0.95: continue
						var pixel: Vector2 = sprite.get_global_transform_with_canvas() * (Vector2(x, y) - Vector2(source.get_size()) * 0.5 + sprite.offset)
						var a = reference.get_pixelv(Vector2i(pixel))
						var b = rendered.get_pixelv(Vector2i(pixel))
						total += 1
						if absf(a.r-b.r) + absf(a.g-b.g) + absf(a.b-b.b) < 0.06: same += 1
				if total == 0:
					push_error("Character has no opaque pixels to verify")
					quit(1)
					return
				var ratio := float(same) / total
				print(house_name, "/", actor.name, " behind=", behind, " unchanged character pixels=", ratio)
				if (behind and ratio >= 0.3) or (not behind and ratio <= 0.97):
					push_error("Incorrect front/back draw ordering")
					quit(1)
					return
				if actor == kid and house_name == "House":
					shot("res://docs/art/crayon/depth_npc_back.png" if behind else "res://docs/art/crayon/depth_npc_front.png")
			actor.global_position = house.get_front_door_position() if actor == kid else Vector2(160, 180)
		house.occlusion_area.monitoring = true
		if house_name != "House":
			kid.visible = false
			player.global_position = house.get_front_door_position()
			await settle()
			shot("res://docs/art/crayon/" + house_name.to_lower() + "_entrance.png")
			kid.visible = true
	map.get_node("DayNightHUD").visible = true
	player.global_position = Vector2(160, 180)
	camera.position = player.global_position + Vector2(0, -35)
	map.get_node("Playmates/Junjun").global_position = map.get_node("House").get_front_door_position()
	await settle()
	shot("res://docs/art/crayon/barrio_player_preview.png")
	print("PASS: native pixel comparisons verify both player and NPC front/back sorting")
	quit()

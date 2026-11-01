extends SceneTree
func _init(): call_deferred("capture")
func capture():
	root.size = Vector2i(1080, 720)
	var world := Node2D.new()
	root.add_child(world)
	var camera := Camera2D.new()
	world.add_child(camera)
	camera.position = Vector2(200, -30)
	camera.zoom = Vector2(1.8, 1.8)
	camera.make_current()
	var player = load("res://scenes/characters/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	player.position = Vector2(-40, 20)
	for i in 4:
		var tanod: TanodPatrol = load("res://scenes/characters/tanod/tanod.tscn").instantiate()
		world.add_child(tanod)
		tanod.set_on_duty(true)
		tanod.set_physics_process(false)
		tanod.position = Vector2(80 + i * 110, 20)
		tanod.vision.hide()
		tanod.get_node("Nametag").text = ["South", "West", "East", "North"][i]
		tanod.sprite.play(["south", "west", "east", "north"][i] + "_walk")
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/tanod_preview.png")
	world.free()
	await process_frame
	quit()

extends SceneTree
func _init(): call_deferred("capture")
func capture():
	root.size = Vector2i(1080, 720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	var clock = map.get_node("DayNightCycle")
	clock.is_paused = true
	map.get_node("DayNightHUD").hide()
	var player = map.get_node("Player")
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	var camera = Camera2D.new()
	map.add_child(camera)
	camera.position = Vector2(128, 60)
	camera.zoom = Vector2(0.27, 0.27)
	camera.make_current()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/living_barrio_day.png")
	clock.set_time(20.0)
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/living_barrio_night.png")
	clock.set_time(13.0)
	camera.position = Vector2(-520, 70)
	camera.zoom = Vector2(1.0, 1.0)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/living_barrio_yard.png")
	clock.set_time(20.0)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/living_barrio_porch.png")
	map.free()
	await process_frame
	quit()

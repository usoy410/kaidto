extends SceneTree
func _init(): call_deferred("run")
func freeze(node: Node):
	node.set_physics_process(false)
	for child in node.get_children(): freeze(child)
func run():
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_size = Vector2i(1080,720)
	root.size = Vector2i(1920,1200)
	var presentation = load("res://scenes/session/rendering/world_presentation.tscn").instantiate()
	root.add_child(presentation)
	current_scene = presentation
	await process_frame
	await process_frame
	var map = presentation.world
	var session = root.get_node("GameSession")
	session.world = map
	session._build_pause_menu()
	map.get_node("DayNightCycle").set_time(20)
	map.get_node("DayNightCycle").is_paused = true
	var player: Player = map.get_node("Player")
	player.set_flashlight_on(true)
	player.movement_ctrl.stamina.current = 55
	freeze(map)
	await create_timer(2).timeout
	DirAccess.make_dir_recursive_absolute("res://build/logs/mobile")
	for preset in [2,1,0]:
		GraphicsProfile.selected = preset
		presentation.resize_world()
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/logs/mobile/%s.png" % GraphicsProfile.NAMES[preset])
		print("GRAPHICS ",GraphicsProfile.NAMES[preset]," output=",root.size," world=",presentation.world_viewport.size," UI=",map.get_node("DayNightHUD").custom_viewport.size)
	session.world = null
	presentation.free()
	await process_frame
	var menu = load(session.MENU).instantiate()
	root.add_child(menu)
	current_scene = menu
	menu._open_settings()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/logs/mobile/settings.png")
	menu.free()
	quit()

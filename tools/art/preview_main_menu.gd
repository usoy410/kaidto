extends SceneTree
func _init(): call_deferred("capture")
func capture():
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1080,720)
	var menu = load("res://scenes/ui/main_menu/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/main_menu_landscape.png")
	menu._open_settings()
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/main_menu_settings.png")
	menu._close_settings()
	root.size = Vector2i(480,854)
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/main_menu_portrait.png")
	menu.free()
	quit()

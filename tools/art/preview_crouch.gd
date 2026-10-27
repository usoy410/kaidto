extends SceneTree

## Stage all five child characters in their runtime crouch poses.
func _init():
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	call_deferred("capture")

func capture():
	root.size = Vector2i(1080, 720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	map.get_node("DayNightCycle").is_paused = true
	map.get_node("DayNightHUD").visible = false
	map.get_node("Props").visible = false
	var player = map.get_node("Player")
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	player.position = Vector2(-180, 270)
	player.movement_ctrl.is_crouching = true
	player.get_node("AnimatedSprite2D").animation = "south_crouch"
	var i = 0
	for kid in map.get_node("Playmates").get_children():
		kid.set_physics_process(false)
		kid.wander_controller.set_physics_process(false)
		kid.position = Vector2(-80 + i * 100, 270)
		kid.taguan_state = Playmate.TaguanState.HIDDEN
		kid.animated_sprite.animation = "south_crouch"
		kid.animated_sprite.pause()
		kid.show_nametag = true
		kid.get_node("PlaymateInteractor").monitoring = false
		i += 1
	var camera = Camera2D.new()
	map.add_child(camera)
	camera.make_current()
	camera.position = Vector2(20, 210)
	camera.zoom = Vector2(1.8, 1.8)
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/crouch_in_game.png")
	quit()

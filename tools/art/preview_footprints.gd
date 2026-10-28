extends SceneTree

## Capture real movement contacts at each house entrance and both tree designs.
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
	var player = map.get_node("Player")
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	for kid in get_nodes_in_group("playmates"):
		kid.visible = false
		kid.collision_layer = 0
		kid.set_physics_process(false)
		kid.get_node("PlaymateWanderController").set_physics_process(false)
	var camera = Camera2D.new()
	map.add_child(camera)
	camera.make_current()
	camera.zoom = Vector2(1.3, 1.3)
	for prop_path in ["House", "House2", "House3", "House4", "Props/TreeLarge6", "Props/TreeLarge1"]:
		var prop = map.get_node(prop_path)
		camera.position = prop.global_position + Vector2(0, -130)
		player.global_position = prop.get_front_door_position() if prop is House else prop.global_position + Vector2(0, 28)
		await physics_frame
		await physics_frame
		player.move_and_collide(Vector2(0, -120))
		player.get_node("AnimatedSprite2D").play("north_idle")
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/art/crayon/contact_" + prop.name.to_lower() + ".png")
	quit()

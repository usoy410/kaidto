extends SceneTree

## Capture each placed rock beside the player using a graphical renderer.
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
		kid.set_physics_process(false)
		kid.get_node("PlaymateWanderController").set_physics_process(false)
	var camera = Camera2D.new()
	map.add_child(camera)
	camera.make_current()
	camera.zoom = Vector2(2, 2)
	for rock_name in ["Rock1", "Rock2", "RockCluster"]:
		var rock = map.get_node("Props/" + rock_name)
		player.global_position = rock.global_position + Vector2(65, 10)
		camera.position = rock.global_position + Vector2(30, -40)
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/art/crayon/" + rock_name.to_lower() + "_preview.png")
	quit()

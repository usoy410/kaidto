extends SceneTree

## Capture the central narra and palm, including real canopy fading using a graphical renderer.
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
	camera.zoom = Vector2(1.3, 1.3)
	for tree_name in ["TreeLarge1", "CoconutTree"]:
		var tree = map.get_node("Props/" + tree_name)
		camera.position = tree.global_position + Vector2(0, -155)
		for behind in [false, true]:
			player.global_position = tree.global_position + (Vector2(0, -200) if behind else Vector2(0, 45))
			await create_timer(0.3).timeout
			await RenderingServer.frame_post_draw
			var label = "narra" if tree_name == "TreeLarge1" else "palm"
			root.get_texture().get_image().save_png("res://docs/art/crayon/" + label + ("_behind.png" if behind else "_front.png"))
	quit()

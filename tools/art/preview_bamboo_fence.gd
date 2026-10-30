extends SceneTree

## Review one fence at runtime scale beside Kaidto; no map placements are persisted.
func _init(): call_deferred("capture")
func capture():
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1080, 720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	map.get_node("DayNightCycle").is_paused = true
	map.get_node("DayNightHUD").hide()
	map.get_node("Props").hide()
	var player = map.get_node("Player")
	player.set_physics_process(false)
	player.get_node("Camera2D").enabled = false
	for kid in map.get_node("Playmates").get_children():
		kid.hide()
		kid.set_physics_process(false)
		kid.wander_controller.set_physics_process(false)
	var fence = load("res://scenes/objects/fences/bamboo_fence.tscn").instantiate()
	map.add_child(fence)
	fence.z_index = player.z_index
	fence.position = Vector2(100, 360)
	player.position = fence.position + Vector2(55, 0)
	player.get_node("AnimatedSprite2D").play("south_idle")
	var camera = Camera2D.new()
	map.add_child(camera)
	camera.position = fence.position + Vector2(-15, -55)
	camera.zoom = Vector2(2.5, 2.5)
	camera.make_current()
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/bamboo_fence_preview.png")
	quit()

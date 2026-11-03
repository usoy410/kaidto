extends SceneTree
func _init(): call_deferred("capture")
func freeze(node: Node):
	node.set_physics_process(false)
	for child in node.get_children(): freeze(child)
func capture():
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1080,720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await physics_frame
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.set_time(18.0)
	clock.is_paused = true
	var player: Player = map.get_node("Player")
	var coord: TaguanMatchCoordinator = map.get_node("TaguanMatchCoordinator")
	var actors: Array[Node2D] = [player]
	for kid in map.get_node("Playmates").get_children(): actors.append(kid)
	coord.start_match(get_nodes_in_group("taguan_base_spots")[0],player,actors)
	coord._begin_seeking_phase()
	freeze(map)
	var session = root.get_node("GameSession")
	session.world = map
	session._build_pause_menu()
	player.movement_ctrl.stamina.current = 55
	player.position = Vector2(-100,270)
	player.facing_direction = Direction8.FacingDirection.EAST
	player.set_flashlight_on(true)
	player._update_flashlight_transform(0,true)
	for i in range(1,actors.size()): actors[i].position = Vector2(-70+(i-1)*240,270)
	var camera: Camera2D = player.get_node("Camera2D")
	camera.zoom = Vector2(2,2)
	camera.reset_smoothing()
	camera.force_update_scroll()
	coord._update_hider_visibility()
	await create_timer(0.4).timeout
	var ui: TaguanIdentifyControl = coord.get_node("CanvasLayer/IdentifyControl")
	ui.begin(-1)
	await create_timer(0.2).timeout
	ui.track(ui.cards[0].get_global_rect().get_center())
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/taguan_identify_drag.png")
	session.world = null
	map.free()
	await process_frame
	quit()

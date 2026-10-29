extends SceneTree

## Stage actual match events to inspect persistent guidance in the native HUD.
func _init(): call_deferred("capture")
func shot(label):
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/taguan_feedback_" + label + ".png")
func capture():
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1080, 720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	map.get_node("DayNightCycle").is_paused = true
	var coord = map.get_node("TaguanMatchCoordinator") as TaguanMatchCoordinator
	coord.set_physics_process(false)
	var player = map.get_node("Player")
	player.set_physics_process(false)
	var kids = map.get_node("Playmates").get_children()
	for kid in kids:
		kid.set_physics_process(false)
		kid.wander_controller.set_physics_process(false)
	var base = map.get_node("Props/TaguanBaseSpot1")
	coord.start_match(base, kids[0], [player, kids[0], kids[1]])
	coord._begin_seeking_phase()
	player.position = Vector2(100, 400)
	kids[0].position = Vector2(0, 400)
	kids[0].vision_cone.align_to_vector(player.position - kids[0].vision_cone.global_position)
	coord._on_taya_spotted_target(player)
	await shot("spotted")
	kids[0].position = player.position + Vector2(-24, 0)
	coord.tag_hider_directly(player)
	await shot("caught")
	coord.roster.save_hider(kids[1], base.position)
	coord.hud.update_chant("SAVE ALL! Ligtas na ang lahat!")
	coord._update_hud_status()
	await shot("saved")
	quit()

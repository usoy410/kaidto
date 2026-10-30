extends SceneTree

func _init(): call_deferred("capture")
func freeze(node):
	node.set_physics_process(false)
	node.set_process(false)
	for child in node.get_children(): freeze(child)
func capture():
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1080, 720)
	RenderingServer.set_default_clear_color(Color("ead9b9"))
	var world = Node2D.new()
	root.add_child(world)
	var directions = ["south", "west", "east", "north"]
	for row in range(2):
		for column in range(4):
			var actor = load("res://scenes/characters/player/player.tscn").instantiate()
			world.add_child(actor)
			actor.get_node("Camera2D").enabled = false
			freeze(actor)
			actor.position = Vector2(180 + column * 240, 280 + row * 320)
			actor.scale = Vector2(2.4, 2.4)
			actor.facing_direction = Direction8.from_vector([Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP][column])
			actor.flashlight_ctrl.update_transform(0, actor.facing_direction, true)
			actor.get_node("AnimatedSprite2D").animation = directions[column] + ("_crouch" if row else "_idle")
			actor.get_node("HeldFlashlight").sync_pose()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/handheld_flashlight_poses.png")
	world.free()
	world = Node2D.new()
	root.add_child(world)
	for row in range(2):
		for column in range(4):
			var actor = load("res://scenes/characters/npc/playmate.tscn").instantiate()
			actor.archetype = [Playmate.Archetype.JUN_JUN, Playmate.Archetype.CARLO, Playmate.Archetype.MAYA, Playmate.Archetype.CARLA][column]
			world.add_child(actor)
			freeze(actor)
			actor.position = Vector2(180 + column * 240, 280 + row * 320)
			actor.scale = Vector2(2.4, 2.4)
			actor.get_node("Nametag").hide()
			actor.get_node("AnimatedSprite2D").animation = "south_crouch" if row else "south_idle"
			actor.vision_cone.facing_angle = PI / 2
			var held = actor.get_node("HeldFlashlight")
			held.lamp.enabled = true
			held.sync_pose()
			held.lamp.enabled = false
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/playmate_flashlights.png")
	world.free()
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	map.get_node("DayNightCycle").is_paused = true
	map.get_node("Player").movement_ctrl.is_crouching = true
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/art/crayon/crayon_action_buttons.png")
	quit()

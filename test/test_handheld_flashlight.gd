extends SceneTree

func _init(): call_deferred("run")
func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	map.get_node("DayNightCycle").is_paused = true
	var player = map.get_node("Player")
	player.set_flashlight_on(true)
	var actors: Array = [player]
	actors.append_array(map.get_node("Playmates").get_children())
	for actor in actors:
		actor.set_physics_process(false)
		var held = actor.get_node("HeldFlashlight")
		var sprite = actor.get_node("AnimatedSprite2D")
		if actor is Playmate:
			actor.wander_controller.set_physics_process(false)
			actor.vision_cone.show()
			held.lamp.enabled = true
		for facing in ["south", "west", "east", "north"]:
			for pose in ["idle", "walk", "crouch", "crouch_walk"]:
				sprite.animation = facing + "_" + pose
				for frame in sprite.sprite_frames.get_frame_count(sprite.animation):
					sprite.frame = frame
					held.sync_pose()
					assert(held.visible)
					assert(held.get_child_count() == 1, "Only the flashlight prop is drawn")
					assert(held.position.y == (-16 if pose.begins_with("crouch") else -23), "Flashlight follows torso height")
					assert(held.lamp.global_position.distance_to(held.to_global(Vector2(18,0))) < 0.01, "Beam starts at lens")
					assert(held.show_behind_parent == (facing == "north"))
	player.flashlight_equipped = false
	player.get_node("HeldFlashlight").sync_pose()
	assert(not player.get_node("HeldFlashlight").visible and not player.flashlight_ctrl.light.enabled)
	player.flashlight_equipped = true
	player.set_flashlight_on(false)
	player.get_node("HeldFlashlight").sync_pose()
	assert(not player.get_node("HeldFlashlight").visible, "Switched-off flashlight is hidden")
	player.set_flashlight_on(true)
	player.get_node("HeldFlashlight").sync_pose()
	assert(player.get_node("HeldFlashlight").visible, "Switching on restores the held flashlight")
	# Toggle every crouch frame through signals, without manually syncing the prop.
	var held = player.get_node("HeldFlashlight")
	var sprite = player.get_node("AnimatedSprite2D")
	for facing in ["south", "west", "east", "north"]:
		sprite.animation = facing + "_crouch_walk"
		for frame in sprite.sprite_frames.get_frame_count(sprite.animation):
			sprite.frame = frame
			player.set_flashlight_on(false)
			assert(not held.visible and not player.flashlight.enabled, "Off crouch prop hides immediately")
			await process_frame
			assert(not held.visible, "Animation cannot restore a switched-off prop")
			player.toggle_flashlight()
			assert(held.visible and player.flashlight.enabled, "Toggle restores crouching prop and beam")
			player.unequip_flashlight()
			assert(not held.visible and not player.flashlight.enabled, "Unequip hides immediately")
			player.equip_flashlight()
			assert(held.visible and player.flashlight.enabled)
	var npc = actors[1]
	npc.vision_cone.hide()
	npc.get_node("HeldFlashlight").lamp.enabled = true
	npc.get_node("HeldFlashlight").sync_pose()
	assert(not npc.get_node("HeldFlashlight").visible, "Hidden NPC lamp cannot leave a floating prop")
	var button = map.get_node("DayNightHUD/CrouchButton")
	assert(button is ActionButton and button.size == Vector2(76,76))
	player.movement_ctrl.is_crouching = false
	button.pressed.emit()
	button._process(0)
	assert(player.movement_ctrl.is_crouching and button.is_active and button.button_pressed)
	player.get_node("PlayerStealth").toggle()
	button._process(0)
	assert(not button.is_active and not button.button_pressed)
	map.free()
	print("ALL HANDHELD FLASHLIGHT AND YUKO BUTTON TESTS PASSED")
	quit()

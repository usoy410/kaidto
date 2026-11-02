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
			held.lamp.enabled = true
		for facing in ["south", "west", "east", "north"]:
			for pose in ["idle", "walk", "crouch", "crouch_walk"]:
				sprite.animation = facing + "_" + pose
				for frame in sprite.sprite_frames.get_frame_count(sprite.animation):
					sprite.frame = frame
					held.sync_pose()
					assert(held.visible)
					assert(Rect2(0,0,128,128).encloses(held.hand_texture.region), "Hand crop remains within source frame")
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

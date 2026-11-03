extends SceneTree

## Exercise real update order after fixed lamps have populated the village.
func _init() -> void:
	call_deferred("run")

func run() -> void:
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	var clock = map.get_node("DayNightCycle")
	clock.is_paused = true
	clock.set_time(20.0)
	await process_frame
	await process_frame
	var player: Player = map.get_node("Player")
	var lighting: BarrioLighting = map.get_node("BarrioLighting")
	# Deliberately exceed the renderer limit, regardless of camera or map changes.
	for index in 20:
		var fixture := BarrioLight.new()
		fixture.position = player.position + Vector2(index * 2, 0)
		map.add_child(fixture)
		lighting.lights.append(fixture)
	var temporary := PointLight2D.new()
	map.add_child(temporary)
	assert(lighting.registry.nodes().has(temporary), "Registry sees runtime light additions")
	map.remove_child(temporary)
	assert(not lighting.registry.nodes().has(temporary), "Registry drops removed lights")
	temporary.free()
	var sample: BarrioLight = lighting.lights.back()
	player.set_physics_process(false)
	for crouching in [false, true]:
		player.movement_ctrl.is_crouching = crouching
		for direction in range(8):
			player.facing_direction = direction
			player._update_animation(false)
			player.set_flashlight_on(false)
			await process_frame
			player.toggle_flashlight()
			for frame in 10:
				await process_frame
				player._update_flashlight_transform(1.0 / 60.0)
				assert(player.flashlight.enabled and player.flashlight.is_visible_in_tree(), "Beam remains powered after village updates")
				assert(player.get_node("HeldFlashlight").visible, "Powered prop follows standing and crouching")
				var rendered := 0
				for node in map.find_children("*", "PointLight2D", true, false):
					if node.enabled and node.is_visible_in_tree(): rendered += 1
				assert(rendered <= BarrioLightBudget.MAX_RENDERED_LIGHTS, "Fixed pools leave room for character lights")
			player.toggle_flashlight()
			assert(not player.get_node("HeldFlashlight").visible, "Off item stays hidden while crouching")
	# Rendering caps may not change stealth exposure or disable physical fixtures.
	var exposure := sample.exposure_at(sample.global_position)
	BarrioLightBudget.apply(map, lighting.lights, player, true)
	assert(is_equal_approx(exposure, sample.exposure_at(sample.global_position)))
	clock.ambient_color_override = Color.BLACK
	await process_frame
	for fixture in lighting.lights:
		assert(not fixture.lamp.visible, "Counting blackout survives the rendering budget")
	clock.ambient_color_override = Color.TRANSPARENT
	await process_frame
	var restored := false
	for fixture in lighting.lights:
		restored = restored or fixture.lamp.visible
	assert(restored, "Fixed pools return after counting")
	map.free()
	print("FLASHLIGHT PERSISTENCE AND LIGHT BUDGET TESTS PASSED")
	quit()

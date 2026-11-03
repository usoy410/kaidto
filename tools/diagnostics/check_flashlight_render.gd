extends SceneTree

## Native-rendered pixel probe with village light updates still running.
var failures := 0
func _init(): call_deferred("run")
func freeze_physics(node: Node):
	node.set_physics_process(false)
	for child in node.get_children(): freeze_physics(child)
func brightness(image: Image) -> float:
	var total := 0.0
	for y in range(330,350):
		for x in range(640,660):
			var pixel := image.get_pixel(x,y)
			total += (pixel.r+pixel.g+pixel.b)/3.0
	return total / 400.0
func capture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run():
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.size = Vector2i(1080,720)
	DirAccess.make_dir_recursive_absolute("res://build/logs")
	print("Build=", OS.get_environment("GITHUB_SHA"), " Godot=",Engine.get_version_info().string," adapter=",RenderingServer.get_video_adapter_name())
	await root.get_node("LightCompatibility").calibrate()
	if ShadowCompatibility.mode != ShadowCompatibility.Mode.PCF5: failures += 1
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame
	freeze_physics(map)
	var player: Player = map.get_node("Player")
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	player.position = Vector2(3000,3000)
	player.facing_direction = Direction8.FacingDirection.EAST
	player._update_animation(false)
	var camera: Camera2D = player.get_node("Camera2D")
	camera.zoom = Vector2.ONE
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()
	camera.force_update_scroll()
	var ground := Polygon2D.new()
	ground.position = player.position
	ground.polygon = PackedVector2Array([Vector2(-600,-400),Vector2(600,-400),Vector2(600,400),Vector2(-600,400)])
	ground.color = Color(0.3,0.3,0.3)
	ground.z_index = -10
	map.add_child(ground)
	for mode in [ShadowCompatibility.Mode.PCF5,ShadowCompatibility.Mode.HARD,ShadowCompatibility.Mode.UNSHADOWED]:
		ShadowCompatibility.mode = mode
		for hour in [6.1,12.0,20.0]:
			clock.set_time(hour)
			player.set_flashlight_on(false)
			await create_timer(1.2).timeout
			var dark_image := await capture()
			dark_image.save_png("res://build/logs/beam_%s_%s_off.png" % [mode,hour])
			var dark := brightness(dark_image)
			player.set_flashlight_on(true)
			for frame in 90:
				player._update_flashlight_transform(1.0 / 60.0, true)
				await process_frame
				if frame in [1,30,89]:
					var lit_image := await capture()
					if frame == 89: lit_image.save_png("res://build/logs/beam_%s_%s_on.png" % [mode,hour])
					var lit := brightness(lit_image)
					print("mode=",mode," hour=",hour," frame=",frame," off=",dark," on=",lit," delta=",lit-dark)
					if lit-dark < 0.03: failures += 1
			player.set_flashlight_on(false)
			await process_frame
			var off_again := brightness(await capture())
			if absf(off_again-dark) > 0.02: failures += 1
	ShadowCompatibility.mode = ShadowCompatibility.Mode.PCF5
	map.free()
	var probe = load("res://scenes/diagnostics/flashlight_probe.tscn").instantiate()
	root.add_child(probe)
	current_scene = probe
	await process_frame
	await probe.run_test("Automated graphics probe")
	if probe.isolated_delta.x < 0.03 or probe.isolated_delta.y < 0.03: failures += 1
	if probe.crowded_delta.x < 0.03 or probe.crowded_delta.y < 0.03: failures += 1
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/logs/mobile_graphics_probe.png")
	probe.free()
	print("RENDER CHECK failures=",failures)
	quit(1 if failures else 0)

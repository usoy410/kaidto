extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, text: String):
	if not ok:
		failures += 1
		push_error(text)
func press(key: Key):
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func run():
	var values := GamePreferences.load_values()
	values.graphics = 1
	values.fullscreen = false
	check(GamePreferences.apply(values,true,"user://test_mobile_prefs.cfg","user://test_mobile_effects.cfg") == OK,"Graphics preference saves")
	check(GamePreferences.load_values("user://test_mobile_prefs.cfg","user://test_mobile_effects.cfg").graphics == 1,"Graphics preference reloads")
	DirAccess.remove_absolute("user://test_mobile_prefs.cfg")
	DirAccess.remove_absolute("user://test_mobile_effects.cfg")
	root.content_scale_size = Vector2i(1080,720)
	root.size = Vector2i(1440,960)
	var presentation = load("res://scenes/session/rendering/world_presentation.tscn").instantiate()
	root.add_child(presentation)
	current_scene = presentation
	await process_frame
	await process_frame
	check(presentation.world_viewport.find_world_2d() != root.find_world_2d(),"World canvas is isolated so it is not drawn twice")
	var map = presentation.world
	var player: Player = map.get_node("Player")
	var hud = map.get_node("DayNightHUD")
	check(not hud.get_node("MovementController").visible, "Gameplay hides the movement pad")
	for control in ["ActionButtons", "FastForwardButton", "CrouchButton"]:
		check(hud.get_node(control).visible, "Gameplay shows " + control)
	for quality in 3:
		GraphicsProfile.selected = quality
		presentation.resize_world()
		await process_frame
		check(presentation.world_viewport.size == Vector2i((Vector2(root.size)*GraphicsProfile.SCALES[quality]).round()),"World buffer matches preset")
		check(map.get_node("DayNightHUD").custom_viewport == root,"HUD draws in full-resolution root")
		check(presentation.world_viewport.get_visible_rect().size == root.get_visible_rect().size,"World and HUD keep the same logical coordinates")
		var old := player.is_flashlight_on()
		press(KEY_F)
		await process_frame
		check(player.is_flashlight_on() != old,"Keyboard flashlight toggles at every scale")
	var session = root.get_node("GameSession")
	session.world = map
	session._build_pause_menu()
	await process_frame
	await process_frame
	press(KEY_ESCAPE)
	await process_frame
	check(paused,"Escape pauses from the root viewport")
	press(KEY_ESCAPE)
	await process_frame
	check(not paused,"Escape resumes the world")
	paused = false
	# Cosmetic pausing must not disable active participants' physics or navigation.
	var kid: Playmate = map.get_node("Playmates").get_child(0)
	kid.global_position = player.global_position + Vector2(2000,0)
	kid.taguan_state = Playmate.TaguanState.HIDING
	kid._update_animation()
	check(not kid.animated_sprite.is_playing(),"Off-screen animation pauses")
	check(kid.is_physics_processing(),"Active hider still simulates physics")
	kid.global_position = player.global_position
	kid._update_animation()
	check(kid.animated_sprite.is_playing(),"Animation resumes near camera")
	# The portrait keyboard picker works across the full-resolution HUD and scaled world.
	var coord: TaguanMatchCoordinator = map.get_node("TaguanMatchCoordinator")
	var other: Playmate = map.get_node("Playmates").get_child(1)
	for node in [player,kid,other,coord]: node.set_physics_process(false)
	for quality in 3:
		GraphicsProfile.selected = quality
		presentation.resize_world()
		player.position = Vector2(3000,3000)
		kid.position = player.position + Vector2(30,0)
		other.position = player.position + Vector2(300,300)
		player.get_node("Camera2D").reset_smoothing()
		player.get_node("Camera2D").force_update_scroll()
		coord.start_match(get_nodes_in_group("taguan_base_spots")[0],player,[player,kid,other])
		coord._begin_seeking_phase()
		player.position = Vector2(3000,3000)
		kid.position = player.position + Vector2(30,0)
		other.position = player.position + Vector2(300,300)
		player.get_node("Camera2D").reset_smoothing()
		player.get_node("Camera2D").force_update_scroll()
		player.facing_direction = Direction8.FacingDirection.EAST
		player.set_flashlight_on(true)
		player._update_flashlight_transform(0,true)
		await physics_frame
		await process_frame
		var ui: TaguanIdentifyControl = coord.get_node("CanvasLayer/IdentifyControl")
		check(ui.action.visible, "Identify shows its action button")
		press(KEY_K)
		await process_frame
		check(ui.popup.visible, "K opens portrait picker at every resolution")
		press(KEY_ESCAPE)
		await process_frame
		check(not ui.popup.visible and not paused, "Escape closes the picker without pausing")
		press(KEY_K)
		await process_frame
		if ui.cards.size() > 0:
			press(KEY_1)
			await process_frame
			check(coord.identification.identified.has(kid), "Number key identifies the selected portrait at every resolution")
		coord.cancel_match()
	var resident: BarrioResident = map.get_node("BarrioLife").residents[0]
	GraphicsProfile.selected = 0
	resident.position = player.position + Vector2(2000,0)
	resident._ambient_delta = 0.0
	resident.pause = 10.0
	resident.speaking = 0.0
	resident.was_resting = resident.should_rest()
	resident.route.clear()
	resident._physics_process(0.1)
	check(is_equal_approx(resident.pause,10),"Far ambient routine waits for its update budget")
	resident._physics_process(0.15)
	check(is_equal_approx(resident.pause,9.75),"Throttled routine receives elapsed time")
	check(not resident.sprite.is_playing(),"Distant resident animation stays paused")
	resident.position = player.position
	resident._physics_process(0.016)
	check(resident.sprite.is_playing(),"Resident animation wakes immediately nearby")
	var spawner := FootstepSpawner.new()
	spawner._spawn_cue(player,player.global_position,Vector2.RIGHT,true)
	for cue in get_nodes_in_group("footstep_cues"):
		check(cue.get_viewport() == presentation.world_viewport,"Gameplay sounds stay in the world viewport")
	session.world = null
	presentation.free()
	await process_frame
	check(not GraphicsProfile.adaptive_active,"Presentation cleanup restores isolated scene defaults")
	print("MOBILE PRESENTATION: ",failures," failures")
	quit(1 if failures else 0)

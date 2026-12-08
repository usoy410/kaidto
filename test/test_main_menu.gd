extends SceneTree
var failures := 0
var session: Node
const SAVE := "user://test_menu_checkpoint.cfg"
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func wait_launch():
	for i in 240:
		await process_frame
		if not session.busy: return
	check(false,"Scene launch completed")
func run():
	session = root.get_node("GameSession")
	session.save_path = SAVE
	if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(SAVE)
	var menu = load(session.MENU).instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	check(menu.continue_button.disabled,"Continue disabled without valid save")
	check(menu.column.get_child_count() == 5 and menu.heading.text == "Kaidto", "Menu contains only the title and four buttons")
	for viewport_size in [Vector2i(1080,720), Vector2i(480,854), Vector2i(640,360)]:
		root.size = viewport_size
		await process_frame
		await process_frame
		var bounds: Rect2 = menu.column.get_global_rect()
		check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(bounds), "Menu fits at %s" % viewport_size)
		check(bounds.get_center().distance_to(Vector2(root.size) * 0.5) < 2.0, "Menu is centered at %s" % viewport_size)
		check(menu.start_button.size.y >= 48, "Buttons retain touch-friendly height")
		for control in menu.column.get_children():
			if control is Button:
				check(absf(control.get_global_rect().get_center().x - root.size.x * 0.5) < 2.0, "Each button is horizontally centered")
	root.size = Vector2i(1080,720)
	await process_frame
	menu._open_settings()
	check(menu.settings_layer != null,"Settings opens")
	menu._close_settings()
	var prefs := GamePreferences.load_values()
	prefs.master = 0.0
	GamePreferences.apply(prefs,false)
	check(AudioServer.is_bus_mute(0),"Master slider can mute all audio")
	prefs.music = 0.35
	prefs.gentle = true
	check(GamePreferences.apply(prefs,true,"user://test_settings.cfg","user://test_effects.cfg") == OK,"Settings persist successfully")
	var saved_prefs := GamePreferences.load_values("user://test_settings.cfg","user://test_effects.cfg")
	check(is_equal_approx(saved_prefs.music,0.35) and saved_prefs.gentle,"Music volume and Gentle effects reload")
	DirAccess.remove_absolute("user://test_settings.cfg")
	DirAccess.remove_absolute("user://test_effects.cfg")
	GamePreferences.apply(GamePreferences.load_values(),false)
	session.enter_world(false)
	await wait_launch()
	check(is_instance_valid(session.world) and session.has_save(),"Start Game enters village and creates checkpoint")
	var world: Node = session.world
	var clock: DayNightCycle = world.get_node("DayNightCycle")
	clock.is_paused = true
	clock.current_day = 3
	clock.set_time(18.0)
	var player: Player = world.get_node("Player")
	player.set_physics_process(false)
	player.position = Vector2(160,180)
	var party := world.get_node("PartyCompanions") as PartyCompanions
	var recruit := world.get_node("Playmates").get_child(0) as Playmate
	var lino: BarrioResident
	for resident in world.get_node("BarrioLife").residents:
		if resident.party_playmate: lino = resident
	check(party.invite(recruit) and party.invite(lino), "A playmate and Lino join the party")
	check(session.save_now() == OK,"World save succeeds")
	var data := WorldCheckpoint.read(SAVE)
	check(data.day == 3 and is_equal_approx(data.hour,18.0),"Clock persists")
	var party_paths := data.get("party", []) as Array
	check(party_paths.size() == 2, "Checkpoint stores both invited friends")
	var legacy_data := data.duplicate()
	legacy_data.erase("party")
	check(WorldCheckpoint.valid(legacy_data), "Checkpoints written before party persistence remain valid")
	check(not WorldCheckpoint.valid({"version":999}),"Invalid save rejected")
	check(WorldCheckpoint.write(SAVE,{"version":999}) == ERR_INVALID_DATA,"Invalid save cannot overwrite good checkpoint")
	check(WorldCheckpoint.read(SAVE).day == 3,"Previous checkpoint survives failed save")
	var coord: TaguanMatchCoordinator = world.get_node("TaguanMatchCoordinator")
	coord.set_physics_process(false)
	var actors: Array[Node2D] = [player]
	for kid in world.get_node("Playmates").get_children(): actors.append(kid)
	var base = get_nodes_in_group("taguan_base_spots")[0]
	coord.series.begin(actors,5)
	coord.series.round_number = 2
	coord.series.results.append({"round":1,"seeker":"Kaidto","saved":3,"caught":1,"next":"Jun-jun"})
	coord.start_match(base,actors[1],actors)
	coord._begin_seeking_phase()
	check(session.save_now() == OK,"Active round checkpoint writes")
	data = WorldCheckpoint.read(SAVE)
	check(data.match.round == 2 and data.match.limit == 5 and data.match.results.size() == 1,"Completed history survives current-round checkpoint")
	check(session.pause_layer.get_node("PauseButton").visible, "Gameplay shows the pause button")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	check(paused and session.pause_panel.visible,"Menu pauses world")
	session.return_to_menu()
	await scene_changed
	await process_frame
	check(not paused and current_scene.continue_button.disabled == false,"Return to menu enables Continue")
	check(current_scene.column.get_child_count() == 5, "A saved visit adds no text to the menu")
	current_scene._start()
	check(current_scene.replace_dialog.visible,"New game asks before replacing save")
	current_scene.replace_dialog.hide()
	session.enter_world(true)
	await wait_launch()
	world = session.world
	party = world.get_node("PartyCompanions") as PartyCompanions
	var restored_paths: Array[String] = []
	for member in party.members():
		restored_paths.append(str(world.get_path_to(member)))
	check(restored_paths == party_paths, "Continue restores both friends in party order")
	coord = world.get_node("TaguanMatchCoordinator")
	coord.set_physics_process(false)
	check(coord.phase == coord.MatchPhase.COUNTING,"Continue restarts unfinished round at counting")
	check(coord.series.round_number == 2 and coord.series.results.size() == 1,"Continue restores round history")
	coord.series.first_caught = world.get_node("Player")
	coord._conclude_round()
	check(session.save_now() == OK,"Round result saves")
	session.return_to_menu()
	await scene_changed
	session.enter_world(true)
	await wait_launch()
	coord = session.world.get_node("TaguanMatchCoordinator")
	coord.set_physics_process(false)
	check(coord.phase == coord.MatchPhase.ROUND_OVER and coord.series.results.size() == 2,"Completed round resumes results without duplicating them")
	check(coord.series.next_seeker == session.world.get_node("Player"),"First-caught next seeker persists")
	coord.advance_round()
	check(coord.series.round_number == 3 and coord.taya == session.world.get_node("Player"),"Restored series advances correctly")
	paused = false
	session.world = null
	current_scene.free()
	DirAccess.remove_absolute(SAVE)
	print("MAIN MENU AND CHECKPOINTS: ",failures," failures")
	quit(1 if failures else 0)

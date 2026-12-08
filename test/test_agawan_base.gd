extends SceneTree

const Match = preload("res://scenes/minigames/agawan/agawan_match.gd")
const Ground = preload("res://scenes/minigames/agawan/agawan_ground.gd")
const Playground = preload("res://scenes/world/barrio_map/agawan_playground.gd")
const NAMES: Array[String] = ["You", "Maya", "Carla", "Jun-jun", "Carlo", "Lino"]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func choose(menu: Node, caption: String) -> void:
	for child in menu.content.get_children():
		if child is Button and child.text.begins_with(caption):
			child.pressed.emit()
			return
	check(false, "Menu action is available: " + caption)


func run() -> void:
	var layout := Ground.new()
	var rock: Vector2 = Ground.ROCKS[0]
	var path_start := rock + Vector2(-64, 0)
	var path_end := rock + Vector2(64, 0)
	check(Ground.move(path_start, path_end) == path_start, "A rock blocks even a fast runner crossing it in one step.")
	var position := path_start
	for i in 12:
		var waypoint := layout.next_waypoint(position, path_end)
		check(Ground.clear(position, waypoint), "Every AI detour segment clears the solid footprint.")
		position = waypoint
		if position == path_end: break
	check(position == path_end, "AI can navigate around a rock to a target on the far side.")
	var rescue := Match.new()
	rescue.setup(NAMES)
	rescue.runners[0].captured = true
	rescue._place_in_waiting_line(rescue.runners[0])
	var waiting_spot := rescue.runners[0].position
	rescue.runners[1].position = Vector2(430, 315)
	rescue.runners[2].position = Vector2(370, 388)
	rescue.command(Match.Order.RESCUE)
	check(rescue.rescue_runner == 1, "Rescue assigns the closest free teammate.")
	check(rescue._ai_direction(2, 2.0).x < 0.0, "The second teammate stays on defense during a rescue.")
	# Observe the ordered route without interference from tag simulation.
	for i in 500:
		var teammate := rescue.runners[1]
		var target := teammate.position + rescue._ai_direction(1, 2.0) * 2.0
		teammate.position = Ground.move(teammate.position, target)
		if teammate.position.distance_to(waiting_spot) <= Match.RESCUE_RADIUS:
			rescue._resolve_rescues()
			break
	check(rescue.rescues == 1 and not rescue.has_caught_runners(0), "An ordered teammate can route around a rock and free the player beside the enemy tree.")
	check(rescue.runners[0].position == waiting_spot, "A rescue frees the player at their waiting position.")
	rescue.tick(1.0 / 60.0, Vector2.ZERO)
	check(rescue.order == Match.Order.ATTACK and rescue.rescue_runner == -1, "The squad returns to its prior order once Blue is free.")
	var rules := Match.new()
	rules.setup(NAMES)
	var blue := rules.runners[0]
	var red := rules.runners[3]
	check(not rules.can_tag(blue, red), "Home base protects both teams.")
	blue.at_home = false
	red.at_home = false
	blue.fresh = 2.0
	red.fresh = 1.0
	check(rules.can_tag(blue, red) and not rules.can_tag(red, blue), "Latest base departure wins a tag.")
	blue.fresh = red.fresh
	check(not rules.can_tag(blue, red) and not rules.can_tag(red, blue), "Simultaneous departures are tied.")
	blue.fresh = 2.0
	blue.position = Vector2(490, 200)
	red.position = Vector2(510, 200)
	red.roll = 0.2
	rules._resolve_tags()
	check(not red.captured, "Dodge roll avoids contact tags.")
	red.roll = 0.0
	var tag_position := red.position
	var reported_spots: Array[Vector2] = []
	rules.runner_tagged.connect(func(_tagger, _target, at): reported_spots.append(at))
	rules._resolve_tags()
	check(red.captured and rules.tags[0] == 1 and reported_spots == [tag_position], "A tag records the contact position for the recap.")
	var red_waiting := red.position
	check(red.waiting_slot == 0 and red_waiting != tag_position and red_waiting.x > Match.BASES[0].x, "Red waits in the first slot beside the enemy tree.")
	rules.tick(1.0 / 60.0, Vector2.ZERO)
	check(red.position == red_waiting and not red.moving, "Caught runners hold their waiting positions.")
	rules.runners[4].position = red.position + Vector2(23, 0)
	rules._resolve_rescues()
	check(not red.captured and red.waiting_slot == -1 and red.protection > 0, "A teammate can free Red by touch and prevent instant recapture.")
	rules.command(Match.Order.DEFEND)
	check(rules.order == Match.Order.DEFEND and rules.rally > 0, "Defend command triggers a timed rally.")
	rules.rally = 0.0
	rules.command(Match.Order.RESCUE)
	check(rules.order == Match.Order.DEFEND and rules.rally == 0.0, "Rescue leaves the current order and rally unchanged when everyone is free.")
	rules.command(Match.Order.ATTACK)
	check(rules.order == Match.Order.ATTACK and rules.rally == 0.0, "A valid order respects the rally cooldown.")
	rules.sprint()
	check(blue.sprint > 0 and blue.sprint_cooldown > 0, "Sprint is a limited burst.")
	blue.position = Match.BASES[1]
	rules._resolve_objectives()
	check(rules.winner == 0, "Touching the opposing base ends the match.")
	var timed := Match.new()
	timed.setup(NAMES)
	timed.time_left = 0.02
	timed.tick(0.03, Vector2.ZERO)
	check(timed.winner == -1, "An uncaptured match is drawn at timeout.")
	var ai := Match.new()
	ai.setup(NAMES)
	for i in 1800:
		ai.tick(1.0 / 60.0, Vector2.ZERO)
	check(ai.winner >= 0, "AI moves and can finish a match without player intervention.")

	var session := root.get_node("GameSession")
	var original_path: String = session.save_path
	session.save_path = "user://test_agawan_checkpoint.cfg"
	session.enter_world(false)
	for i in 300:
		await process_frame
		if not session.busy: break
	check(is_instance_valid(session.world), "New Game opens the barrio.")
	if not is_instance_valid(session.world):
		quit(1)
		return
	var world: Node = session.world
	var recruiter: Node = world.get_node("AgawanRecruitment")
	var shared_party := world.get_node("PartyCompanions") as PartyCompanions
	var player: Node2D = world.get_node("Player")
	var party := world.get_node("Playmates").get_children()
	var lino: BarrioResident
	var bert: BarrioResident
	for resident in world.get_node("BarrioLife").residents:
		if resident.greeting_name == "Lino": lino = resident
		if resident.greeting_name == "Mang Bert": bert = resident
	check(is_instance_valid(lino) and shared_party.accepts(lino), "Lino is a visible recruit for Agawan Base.")
	check(is_instance_valid(bert) and not shared_party.accepts(bert), "Mang Bert remains a resident and cannot be recruited.")
	if lino == null or bert == null:
		quit(1)
		return
	for direction in ["south", "west", "east", "north"]:
		check(lino.animation_frames.has_animation(direction + "_idle") and lino.animation_frames.get_frame_count(direction + "_walk") == 4, "Lino has an idle and walking animation facing " + direction)
	party.append(lino)
	var menu := world.get_node("PlaymateMenu")
	var start := player.position
	var playground := world.get_node("AgawanPlayground") as Node2D
	check(playground.is_visible_in_tree(), "The Agawan court is visible in the barrio before recruitment.")
	var terrain := world.get_node("isometric_base") as TileMapLayer
	for corner in [Match.FIELD.position, Match.FIELD.end, Vector2(Match.FIELD.position.x, Match.FIELD.end.y), Vector2(Match.FIELD.end.x, Match.FIELD.position.y)]:
		var court_point := playground.to_global((corner - Vector2(480, 260)) * Playground.COURT_SCALE)
		check(terrain.get_cell_source_id(terrain.local_to_map(terrain.to_local(court_point))) >= 0, "A full-size court corner stands on walkable ground.")
	player.global_position = playground.to_global(Playground.ENTRY)
	player.interact()
	check(not paused and recruiter.court_screen == null, "Court interaction leaves exploration active when the roster is short.")
	for actor in party:
		player.global_position = actor.global_position
		player.interact()
		choose(menu, "Invite to Play")
		check(paused and is_instance_valid(menu.overlay) and shared_party.has_member(actor), "Inviting a child opens the updated Play menu.")
		if shared_party.members().size() < 5:
			check(not recruiter.is_ready(), "Agawan Base stays locked below six players.")
			choose(menu, "Keep inviting")
		else:
			choose(menu, "Close")
		check(not paused and menu.overlay == null, "Closing Play resumes the barrio.")
	check(shared_party.members().size() == 5, "The party includes all five kids, including Lino.")
	var play_button := world.get_node("DayNightHUD/PlayButton") as Button
	check(play_button.visible, "The play button is available after recruiting.")
	play_button.pressed.emit()
	await process_frame
	await process_frame
	var start_button: Button
	for child in menu.content.get_children():
		if child is Button and child.text == "Agawan Base · 6/6":
			start_button = child
			break
	check(start_button != null and not start_button.disabled, "A full party can start Agawan Base.")
	if start_button != null:
		var motion := InputEventMouseMotion.new()
		motion.position = start_button.get_global_rect().get_center()
		motion.global_position = motion.position
		root.push_input(motion, true)
		check(root.gui_get_hovered_control() == start_button, "The Start button is under the pointer in the viewport.")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = start_button.get_global_rect().get_center()
		click.global_position = click.position
		click.pressed = true
		root.push_input(click, true)
		click = click.duplicate()
		click.pressed = false
		root.push_input(click, true)
	player.position = start
	var screen: Node = recruiter.court_screen
	check(is_instance_valid(screen) and paused, "Clicking Start opens the match and keeps the barrio paused.")
	if not is_instance_valid(screen):
		quit(1)
		return
	await process_frame
	await process_frame
	check(screen.field.size.is_equal_approx(root.get_visible_rect().size), "Court uses the full game viewport.")
	check(screen.shortcuts.get_child_count() == 4, "Court shows its four action buttons.")
	check(screen.root_ui.find_children("*", "MovementController", true, false).is_empty(), "Court has no on-screen movement pad.")
	check(screen.stage == screen.Stage.COUNTDOWN, "Start launches the countdown directly.")
	check(screen.state.runners[5].title == "Lino" and screen.court.sprites[5].sprite_frames == lino.animation_frames, "Agawan Base uses Lino’s sprite and name.")
	screen.countdown = 0.0
	await physics_frame
	await physics_frame
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_Q
	shortcut.pressed = true
	root.push_input(shortcut)
	check(screen.orders.visible and screen.rescue_button.disabled, "Q shows the orders and marks Rescue unavailable when Blue is free.")
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_2
	shortcut.pressed = true
	root.push_input(shortcut)
	check(screen.state.order == Match.Order.DEFEND and not screen.orders.visible, "Keyboard selection issues a team order.")
	screen.orders_button.pressed.emit()
	screen.orders.get_child(0).pressed.emit()
	check(screen.state.order == Match.Order.ATTACK and not screen.orders.visible, "The attack button issues an order.")
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_ESCAPE
	shortcut.pressed = true
	root.push_input(shortcut)
	var paused_time: float = screen.state.time_left
	await physics_frame
	await physics_frame
	check(screen.stage == screen.Stage.PAUSED and screen.state.time_left == paused_time, "Pause stops the court clock.")
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_ENTER
	shortcut.pressed = true
	root.push_input(shortcut)
	check(screen.stage == screen.Stage.LIVE, "Enter resumes the match.")
	var controlled: Match.Runner = screen.state.runners[0]
	var first_caught: Match.Runner = screen.state.runners[3]
	var second_caught: Match.Runner = screen.state.runners[4]
	controlled.at_home = false
	controlled.position = Vector2(482, 226)
	controlled.fresh = 10.0
	first_caught.at_home = false
	first_caught.position = Vector2(501, 228)
	second_caught.at_home = false
	second_caught.position = Vector2(482, 248)
	var first_contact := first_caught.position
	var second_contact := second_caught.position
	screen.state._resolve_tags()
	check(first_caught.waiting_slot == 0 and second_caught.waiting_slot == 1 and first_caught.position != second_caught.position, "Two caught teammates take separate slots.")
	var match_time: float = screen.state.time_left
	var fitted_scale: float = screen.court.scale.x
	screen._physics_process(0.01)
	check(screen.stage == screen.Stage.TAG and screen.feedback.text == "You tagged %s" % first_caught.title, "The tag pause identifies the player as You.")
	check(screen._tag_caption(first_caught, controlled) == "Tagged by %s" % first_caught.title, "A tag on the player never displays a personal name.")
	check(screen.timer_label.text == "05:00", "The match header shows the timer alone.")
	check(not screen.shortcuts.visible and screen.court.replay_target == first_caught, "The recap hides keyboard hints and focuses on the caught runner.")
	check(screen.court.tag_positions.get(first_caught) == first_contact, "The tag recap starts at the original point of contact.")
	screen._physics_process(0.20)
	check(screen.state.time_left == match_time and screen.court.scale.x > fitted_scale, "The camera zooms while match time is paused.")
	screen._physics_process(0.51)
	check(not screen.court.tag_positions.has(first_caught) and screen.court.tag_positions.get(second_caught) == second_contact, "The first player appears in the line while the second waits for their recap.")
	check(screen.feedback.text == "You tagged %s" % first_caught.title, "The tag caption stays readable without an arrival message.")
	screen.state._finish(0)
	check(screen.stage == screen.Stage.TAG, "A winning tag does not interrupt the recap.")
	screen._physics_process(0.80)
	check(screen.stage == screen.Stage.TAG and screen.feedback.text.contains(second_caught.title), "Simultaneous tags each show a recap.")
	screen._physics_process(1.40)
	check(screen.stage == screen.Stage.RESULT and screen.state.time_left == match_time and is_equal_approx(screen.court.scale.x, fitted_scale), "The last recap restores the court view and shows results.")
	check(screen.shortcuts.visible and screen.court.replay_target == null, "The usual presentation returns after the last recap.")
	var replay := InputEventKey.new()
	replay.physical_keycode = KEY_F
	replay.pressed = true
	root.push_input(replay)
	check(screen.stage == screen.Stage.COUNTDOWN and screen.state.winner == -2 and paused, "Keep playing starts a fresh Agawan Base match.")
	check(screen.state.runners.size() == 6 and screen.state.runners[5].title == "Lino" and screen.state.tags == [0, 0], "Replay preserves the roster and resets match stats.")
	screen.state._finish(0)
	root.push_input(shortcut.duplicate())
	await process_frame
	check(not paused and player.position.distance_to(start) < 3.0, "Results return to the same barrio location.")
	var data := WorldCheckpoint.read(session.save_path)
	check(data.get("agawan_gmrc", {}).get("cooperation") == 20, "Both matches award rewards saved with the barrio checkpoint.")
	check(shared_party.members().is_empty() and not play_button.visible, "Ending a completed match disbands the party and hides Play.")
	player.global_position = playground.global_position
	player.interact()
	check(not paused and recruiter.court_screen == null, "The court requires a fresh party after ending a match.")
	for actor in party: shared_party.invite(actor)
	player.interact()
	check(paused and is_instance_valid(recruiter.court_screen), "Interact starts the game from inside the unlabelled court.")
	if is_instance_valid(recruiter.court_screen): recruiter.court_screen._return()
	data.erase("agawan_gmrc")
	check(WorldCheckpoint.valid(data), "Existing checkpoints remain valid.")
	session.return_to_menu()
	await scene_changed
	DirAccess.remove_absolute(session.save_path)
	session.save_path = original_path
	print("AGAWAN BASE: %d failures" % failures)
	quit(int(failures > 0))

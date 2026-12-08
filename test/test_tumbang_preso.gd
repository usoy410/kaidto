extends SceneTree

const Match = preload("res://scenes/minigames/tumbang/preso_match.gd")
const NAMES: Array[String] = ["Kaidto", "Maya", "Carlo"]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if condition: return
	failures += 1
	push_error(message)

func advance(game: Match, frames: int, motion := Vector2.ZERO) -> void:
	for i in frames:
		game.tick(1.0 / 60.0, motion)

func choose(menu: Node, caption: String) -> void:
	for child in menu.content.get_children():
		if child is Button and not child.disabled and child.text.begins_with(caption):
			child.pressed.emit()
			return
	check(false, "Menu action is available: " + caption)


func finish_selection(game: Match, offsets: Array[float]) -> void:
	for offset in offsets:
		var start := game.runners[game.thrower].position
		game.toss((Vector2(start.x, Match.LINE + offset) - start) / Match.THROW_SCALE)
		game.tick(Match.FLIGHT_TIME, Vector2.ZERO)

func start_match(names: Array[String] = NAMES) -> Match:
	var game := Match.new()
	game.setup(names)
	var offsets: Array[float] = []
	for i in names.size():
		offsets.append(45.0 if i == 2 else 0.0)
	finish_selection(game, offsets)
	return game

func check_rules() -> void:
	var selection := Match.new()
	selection.setup(NAMES)
	selection.toss(Vector2(2, 0))
	check(selection.airborne == null, "A short drag does not toss.")
	finish_selection(selection, [30.0, 0.0, 30.0])
	check(selection.taya == 0 and selection.thrower == 1, "The farthest opening toss chooses tayá, with party order breaking ties.")
	check(selection.remaining == Match.DURATION, "The session timer starts after selection.")

	var game := start_match()
	var player := game.runners[0]
	advance(game, 60, Vector2.UP)
	check(player.position.y == Match.LINE, "Hitters cannot cross the toe line before throwing.")
	player.position.y = 412.0
	var landing := game.landing((Match.CAN - player.position) / Match.THROW_SCALE)
	game.quick_aim()
	advance(game, 18)
	var progress := game.flight_time / Match.FLIGHT_TIME
	check(game.airborne.position.is_equal_approx(Match.flight_position(game.flight_start, landing, progress)) and is_equal_approx(game.height, Match.arc_height(progress)), "The airborne slipper follows the aim preview.")
	advance(game, 22)
	var primary := player.slippers[0]
	check(game.thrower == 1 and primary.state == Match.SlipperState.GROUND, "The next hitter can throw with an earlier slipper still on the ground.")
	check(primary.position.is_equal_approx(landing), "The slipper lands at its predicted point.")
	check(game.can_hits == 1 and game.can_state == Match.CanState.FALLEN and game.can_position.distance_to(Match.CAN) < Match.CAN_ZONE_RADIUS, "A direct throw topples the can inside the circle.")
	game.runners[1].position = primary.position
	game._update_retrievals()
	check(primary.state == Match.SlipperState.GROUND, "Only a slipper's owner can pick it up.")
	game.runners[1].position.y = Match.LINE + 20.0
	game.toss(Vector2.LEFT * 65)
	check(game.airborne == game.runners[1].slippers[0], "A second hitter can toss before the first hitter picks up.")
	player.position = landing
	advance(game, 1)
	check(game.is_returning(0) and not game.can_tag(0), "Tagging stays disabled after pickup while the can is down.")
	player.position.y = Match.LINE
	advance(game, 1)
	check(game.clean_returns == 1 and not game.can_tag(0) and game.can_state == Match.CanState.FALLEN, "A return counts immediately even while the can is down.")

	var clean := start_match()
	clean.quick_aim()
	for i in 200:
		if clean.clean_returns > 0 or clean.phase != Match.Phase.PLAY: break
		var runner := clean.runners[0]
		var target := Vector2(runner.position.x, Match.LINE + 8.0) if clean.is_returning(0) else clean.flight_end
		clean.tick(1.0 / 60.0, runner.position.direction_to(target))
	check(clean.clean_returns == 1 and clean.taya != 0, "Kaidto can complete a safe retrieval at normal speed after a hit.")

	var passing := start_match()
	passing.toss(Vector2(-65, -27))
	advance(passing, 40)
	passing._set_thrower(0)
	passing.runners[0].position.y = Match.LINE
	advance(passing, 1, Vector2.UP)
	check(passing.thrower == 1, "Crossing to retrieve instead of using the spare frees the throw slot.")
	advance(passing, 100)
	check(passing.runners[1].slippers[0].state != Match.SlipperState.HELD, "The NPC takes the freed turn without player input.")

	var miss := start_match()
	miss.toss(Vector2(-65, -27))
	advance(miss, 40)
	player = miss.runners[0]
	primary = player.slippers[0]
	var guard := miss.runners[miss.taya]
	check(miss.can_state == Match.CanState.UPRIGHT and miss.can_hits == 0 and primary.missed, "A missed throw leaves the can upright.")
	player.position = Vector2(500, 260)
	guard.position = Vector2(526, 260)
	miss.tick(0.0, Vector2.ZERO)
	check(miss.phase == Match.Phase.PLAY, "A tayá in range cannot tag before pickup.")
	player.position.y = Match.LINE
	miss.toss(Vector2.LEFT * 65)
	advance(miss, 40)
	check(miss.can_throw(0), "A hitter who stays behind after a miss gets their next turn with a spare.")
	miss.toss(Vector2(58, -29))
	advance(miss, 40)
	check(player.slippers[1].state == Match.SlipperState.GROUND and not miss.can_throw(0), "Both missed slippers stay in play and a third throw is unavailable.")
	player.position = primary.position
	guard.position = primary.position + Vector2(26, 0)
	miss.roll(Vector2.LEFT)
	miss.tick(0.0, Vector2.ZERO)
	check(miss.phase == Match.Phase.DECISION, "A legal close tag after pickup opens Honesty even during a roll.")
	var time := miss.remaining
	advance(miss, 40)
	check(is_equal_approx(time, miss.remaining), "The clock pauses during the decision.")
	miss.resolve_call(false)
	check(miss.admitted == 0 and miss.taya == 0 and miss.thrower == 2, "Denying a confirmed tag still exchanges roles.")
	check(not miss.has_thrown(0) and miss.airborne == null, "Role changes clear leftover slippers.")

	var out := start_match()
	var shooter := out.runners[0]
	var target := Match.CAN + shooter.position.direction_to(Match.CAN) * 65.0
	out.runners[out.taya].position = Match.CAN
	out.toss((target - shooter.position) / Match.THROW_SCALE)
	advance(out, 40)
	check(out.can_position.distance_to(Match.CAN) > Match.CAN_ZONE_RADIUS, "A through throw can knock the can outside its circle even with the tayá in the path.")
	guard = out.runners[out.taya]
	guard.position = out.can_position
	out.tick(0.0, Vector2.ZERO)
	check(out.can_state == Match.CanState.CARRYING, "Reaching an out-of-circle can makes the tayá carry it back.")
	out._update_can(Match.RESET_TIME)
	check(out.can_state == Match.CanState.CARRYING, "The can cannot be reset outside the circle.")
	guard.position = Match.CAN
	out._update_can(Match.RESET_TIME)
	check(out.can_state == Match.CanState.UPRIGHT and out.can_position == Match.CAN, "The tayá restores the can upright in the circle.")

	var chase := start_match()
	player = chase.runners[0]
	guard = chase.runners[chase.taya]
	player.slippers[0].state = Match.SlipperState.CARRIED
	player.position = Vector2(410, 230)
	guard.position = Vector2(436, 230)
	chase._set_thrower(1)
	chase.toss((Match.CAN - chase.runners[1].position) / Match.THROW_SCALE)
	chase._fly(Match.FLIGHT_TIME)
	chase.tick(0.0, Vector2.ZERO)
	check(chase.phase == Match.Phase.PLAY and chase.can_state != Match.CanState.UPRIGHT, "A hit by a second hitter suspends tagging during a chase.")
	guard.position = chase.can_position + Vector2(-25, 0)
	player.position = guard.position + Vector2(-26, 0)
	chase.can_reset = Match.RESET_TIME - 0.01
	advance(chase, 1)
	check(chase.phase == Match.Phase.DECISION, "A valid tag can occur immediately when the can is upright again.")
	chase.resolve_call(true)
	check(chase.taya == 0 and chase.admitted == 1, "Admitting a legal tag credits Honesty and makes Kaidto tayá.")
	var npc := chase.runners[1]
	npc.slippers[0].state = Match.SlipperState.CARRIED
	npc.position = Vector2(500, 260)
	chase.runners[0].position = Vector2(510, 260)
	chase.tick(0.0, Vector2.ZERO)
	check(chase.taya == 1 and chase.thrower == 0, "Kaidto can tag a returning NPC and become a hitter.")
	chase.remaining = 0.01
	advance(chase, 1)
	check(chase.phase == Match.Phase.OVER, "The clock ends the session.")

	for count in range(4, 7):
		var names: Array[String] = ["Kaidto", "Maya", "Carlo", "Carla", "Jun-jun", "Lino"]
		var larger := start_match(names.slice(0, count))
		var seen := {}
		for i in count - 1:
			var start := larger.runners[larger.thrower].position
			seen[larger.thrower] = true
			larger.toss((Match.CAN - start) / Match.THROW_SCALE)
			larger.tick(Match.FLIGHT_TIME, Vector2.ZERO)
			check(larger.thrower != larger.taya, "The guard is skipped in %d-player rotation." % count)
		check(seen.size() == count - 1, "Each hitter can throw before any retrieval in a %d-player session." % count)

func run() -> void:
	check_rules()
	var session := root.get_node("GameSession")
	var original_path: String = session.save_path
	session.save_path = "user://test_tumbang_checkpoint.cfg"
	session.enter_world(false)
	for i in 300:
		await process_frame
		if not session.busy: break
	var world: Node = session.world
	check(is_instance_valid(world), "New Game opens the barrio.")
	if not is_instance_valid(world):
		quit(1)
		return
	var recruiter: Node = world.get_node("TumbangRecruitment")
	var party := world.get_node("PartyCompanions") as PartyCompanions
	var barrio_player: Node2D = world.get_node("Player")
	var menu := world.get_node("PlaymateMenu")
	var start := barrio_player.position
	var playmates := world.get_node("Playmates").get_children()
	barrio_player.global_position = playmates[0].global_position
	var actions := world.find_child("ActionButtons", true, false) as ActionButtons
	actions.interact_button.pressed.emit()
	check(paused and menu.actor == playmates[0], "The HUD Interact button opens one menu for the nearby playmate.")
	choose(menu, "Talk")
	check(not paused and party.members().is_empty() and not playmates[0].is_invited, "Talking resumes exploration and leaves the playmate uninvited.")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world.get_viewport().push_input(key)
	check(paused and menu.actor == playmates[0], "E opens the same menu.")
	choose(menu, "Close")
	check(not paused and party.members().is_empty(), "Backing out does not recruit anyone.")
	var cycle := world.get_node("DayNightCycle")
	cycle.set_time(13.0)
	var recruits: Array[Node] = playmates.duplicate()
	for resident in world.get_node("BarrioLife").residents:
		if resident.party_playmate: recruits.append(resident)
	for i in recruits.size():
		var kid := recruits[i] as Node2D
		barrio_player.global_position = kid.global_position
		barrio_player.interact()
		choose(menu, "Invite to Play")
		check(paused and is_instance_valid(menu.overlay) and party.has_member(kid), "Inviting a friend opens the updated Play menu.")
		check(recruiter.is_ready() == (i >= 1), "Tumbang Preso unlocks with three players and stays ready as the party grows.")
		choose(menu, "Keep inviting" if i < recruits.size() - 1 else "Close")
		if i == 1:
			key = InputEventKey.new()
			key.physical_keycode = KEY_G
			key.pressed = true
			root.push_input(key)
			check(paused and menu.overlay != null, "G opens the game picker after inviting.")
			for option in menu.content.get_children():
				if option is Button and option.text.begins_with("Taguan"):
					check(option.disabled, "Daytime Taguan is disabled.")
			choose(menu, "Tumbang Preso")
			var trio: Node = recruiter.court_screen
			check(is_instance_valid(trio) and trio.game.runners.size() == 3, "The Play menu can start a three-player round.")
			if is_instance_valid(trio): trio._leave()
			await process_frame
			check(party.members().size() == 2, "Returning to the barrio keeps the shared party.")
	check(party.members().size() == 5, "A six-person party includes Lino.")
	root.push_input(key.duplicate())
	choose(menu, "Tumbang Preso")
	barrio_player.position = start
	var screen: Node = recruiter.court_screen
	check(is_instance_valid(screen) and paused, "The Start button opens Tumbang and pauses exploration.")
	if not is_instance_valid(screen):
		quit(1)
		return
	await process_frame
	await process_frame
	check(screen.stage == screen.Stage.LIVE, "One Start action opens Tumbang in its playable state.")
	check(screen.game.runners.size() == 6 and screen.game.runners[5].title == "Lino", "Tumbang uses all six party members.")
	check(not world.get_node("AgawanRecruitment").start_match(true), "An open court blocks starting another game.")
	check(screen.board.size.is_equal_approx(root.get_visible_rect().size), "Court uses the full game viewport.")
	check(screen.toss_button.visible, "Court shows its throw button.")
	check(screen.ui.find_children("*", "MovementController", true, false).is_empty(), "Court has no on-screen movement pad.")
	var origin: Vector2 = screen.board.size * 0.5
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = origin
	screen.board.gui_input.emit(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = origin
	screen.board.gui_input.emit(release)
	check(screen.game.can_throw(0), "Clicking the court without pulling back does not launch.")
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.pressed = true
	touch.position = origin
	screen.board.gui_input.emit(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = origin - (Vector2(screen.game.runners[0].position.x, Match.LINE) - screen.game.runners[0].position) / Match.THROW_SCALE * screen.court.scale.x
	screen.board.gui_input.emit(drag)
	check(screen.court.aim.length() > 12.0, "Touch drag shows the aim preview.")
	var planted: Vector2 = screen.game.runners[0].position
	Input.action_press("move_right")
	screen._physics_process(1.0 / 60.0)
	check(screen.game.runners[0].position == planted, "The thrower stands still while the aiming finger is down.")
	Input.action_release("move_right")
	var cancel := InputEventScreenTouch.new()
	cancel.index = touch.index
	cancel.canceled = true
	cancel.position = drag.position
	screen.board.gui_input.emit(cancel)
	check(screen.game.can_throw(0) and screen.court.aim == Vector2.ZERO, "Cancelled touches clear aim without launching.")
	screen.board.gui_input.emit(touch)
	screen.board.gui_input.emit(drag)
	touch.pressed = false
	touch.position = drag.position
	screen.board.gui_input.emit(touch)
	check(screen.game.airborne != null, "Releasing a touch drag launches the opening toss.")
	advance(screen.game, 40)
	check(is_equal_approx(screen.game.flight_end.y, Match.LINE), "The opening court toss can land on the toe line.")
	finish_selection(screen.game, [0.0, 45.0, 0.0, 0.0, 0.0])
	screen.board.gui_input.emit(press)
	var mouse_drag := InputEventMouseMotion.new()
	mouse_drag.position = origin - (Match.CAN - screen.game.runners[0].position) / Match.THROW_SCALE * screen.court.scale.x
	screen.board.gui_input.emit(mouse_drag)
	release.position = mouse_drag.position
	screen.board.gui_input.emit(release)
	advance(screen.game, 40)
	check(screen.game.can_hits == 1, "A mouse drag throw hits the can in the main game.")
	var pause_button := screen.toss_button.get_parent().get_child(3) as Button
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = pause_button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	check(screen.stage == screen.Stage.PAUSE, "Clicking Pause opens the round menu.")
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_ENTER
	shortcut.pressed = true
	root.push_input(shortcut)
	check(screen.stage == screen.Stage.LIVE, "Enter resumes the round.")
	screen.game._reset_can()
	screen.game.runners[0].slippers[0].state = Match.SlipperState.CARRIED
	screen.game.runners[0].position = Vector2(500, 260)
	screen.game.runners[2].position = Vector2(526, 260)
	screen.game.tick(0.0, Vector2.ZERO)
	check(screen.stage == screen.Stage.DECISION, "The honesty dialog opens from game contact.")
	var admit := InputEventKey.new()
	admit.physical_keycode = KEY_Y
	admit.pressed = true
	root.push_input(admit)
	check(screen.game.taya == 0, "Admitting the tag changes the player's role.")
	screen.game.remaining = 0.01
	screen.game.tick(0.02, Vector2.ZERO)
	check(screen.stage == screen.Stage.RESULTS, "The match displays results when the clock runs out.")
	var data := WorldCheckpoint.read(session.save_path)
	check(data.get("tumbang_gmrc", {}).get("honesty") == 5, "Honesty reward is saved when the round ends.")
	check(data.get("tumbang_gmrc", {}).get("sportsmanship") == 5, "Sportsmanship is saved alongside honesty.")
	var replay := InputEventKey.new()
	replay.physical_keycode = KEY_F
	replay.pressed = true
	root.push_input(replay)
	check(screen.stage == screen.Stage.LIVE and screen.game.phase == Match.Phase.SELECTION and paused, "Replay starts opening tosses with the same paused party.")
	check(screen.game.runners.size() == 6 and screen.game.admitted == 0, "Replay retains the roster and clears session stats.")
	finish_selection(screen.game, [0.0, 0.0, 45.0, 0.0, 0.0, 0.0])
	screen.game.remaining = 0.01
	screen.game.tick(0.02, Vector2.ZERO)
	screen.game.tick(0.02, Vector2.ZERO)
	data = WorldCheckpoint.read(session.save_path)
	check(data.get("tumbang_gmrc", {}).get("sportsmanship") == 10, "Replay awards GMRC once per completed session.")
	root.push_input(shortcut.duplicate())
	await process_frame
	check(not paused and barrio_player.position.distance_to(start) < 3.0, "Returning preserves the player's barrio location.")
	check(party.members().is_empty(), "Ending Tumbang Preso disbands the party.")
	recruiter.totals.honesty = 0
	check(WorldCheckpoint.restore(world, data) and recruiter.totals.honesty == 5, "Reload restores Tumbang GMRC totals.")
	data.erase("tumbang_gmrc")
	check(WorldCheckpoint.valid(data), "Older checkpoints remain valid.")
	cycle.set_time(20.0)
	for kid in recruits: party.invite(kid)
	key = InputEventKey.new()
	key.physical_keycode = KEY_G
	key.pressed = true
	root.push_input(key)
	check(paused and menu.overlay != null, "G opens Play away from a playmate.")
	choose(menu, "Taguan")
	var taguan := world.get_node("TaguanMatchCoordinator") as TaguanMatchCoordinator
	check(not paused and menu.overlay == null and taguan.phase == taguan.MatchPhase.SETUP, "The shared party can start Taguan at night.")
	check(taguan._setup_participants.size() == 5, "Taguan uses the four eligible playmates and the player.")
	taguan.cancel_match()
	check(party.members().is_empty(), "Ending Taguan disbands the party, including children outside the Taguan roster.")
	session.return_to_menu()
	await scene_changed
	DirAccess.remove_absolute(session.save_path)
	session.save_path = original_path
	print("TUMBANG PRESO: %d failures" % failures)
	quit(int(failures > 0))

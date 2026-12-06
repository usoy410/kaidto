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
		if child is Button and child.text.begins_with(caption):
			child.pressed.emit()
			return
	check(false, "Menu action is available: " + caption)


func run() -> void:
	var game := Match.new()
	game.setup(NAMES)
	game.toss(Vector2(2, 0))
	check(game.phase == Match.Phase.AIM, "A short drag does not throw.")
	game.quick_aim()
	advance(game, 40)
	check(game.phase == Match.Phase.RETRIEVE and game.scores == [1, 0] and not game.can_up, "An aimed throw hits the can and scores a point.")
	check(game.slipper.distance_to(Match.CAN) < 1.0, "The slipper lands at its predicted point.")
	var player := game.runners[0]
	player.position = game.slipper
	game.tick(1.0 / 60.0, Vector2.ZERO)
	check(game.has_slipper, "Thrower retrieves the slipper by touching it.")
	player.position.y = Match.LINE + 18.0
	advance(game, 190)
	check(game.clean_returns == 1 and game.thrower == 1, "A safe return and can reset hand the turn to the other thrower.")
	check(game.can_up, "Taya replaces the can before play continues.")
	advance(game, 180)
	check(game.scores[1] > 0 or game.phase == Match.Phase.RETRIEVE or game.thrower != 1, "NPC thrower takes a turn without player input.")

	var clean := Match.new()
	clean.setup(NAMES)
	var landing := clean.landing((Match.CAN - clean.runners[0].position) / Match.THROW_SCALE)
	clean.quick_aim()
	advance(clean, 18)
	var progress := clean.flight_time / Match.FLIGHT_TIME
	check(clean.slipper.is_equal_approx(Match.flight_position(clean.flight_start, landing, progress)) and is_equal_approx(clean.height, Match.arc_height(progress)), "The airborne slipper follows the same position and height as the preview.")
	for i in 220:
		if clean.thrower != 0 or clean.phase == Match.Phase.DECISION: break
		var runner := clean.runners[0]
		var target := Vector2(runner.position.x, Match.LINE + 5) if clean.has_slipper and clean.phase == Match.Phase.RETRIEVE else landing
		clean.tick(1.0 / 60.0, runner.position.direction_to(target))
	check(clean.clean_returns == 1 and clean.taya != 0, "A direct normal-speed retrieval succeeds after a good throw.")

	var miss := Match.new()
	miss.setup(NAMES)
	miss.toss(Vector2.LEFT * 65)
	advance(miss, 40)
	check(miss.can_up and miss.scores == [0, 0] and not miss.has_slipper, "A missed throw leaves the can up and the slipper recoverable.")
	miss.dash()
	check(miss.runners[0].dash > 0 and miss.runners[0].dash_cd > 0, "Dash starts a short burst and cooldown.")
	miss.runners[0].position = Vector2(500, 260)
	miss.runners[2].position = Vector2(526, 260)
	miss.roll(Vector2.LEFT)
	miss._retrieve(0.0)
	check(miss.phase == Match.Phase.RETRIEVE, "A roll evades a close tag.")
	miss.runners[0].roll = 0.0
	miss._retrieve(0.0)
	check(miss.phase == Match.Phase.DECISION, "A close tag on Kaidto opens the honesty decision.")
	var time := miss.remaining
	advance(miss, 40)
	check(is_equal_approx(time, miss.remaining), "The clock pauses during the decision.")
	miss.resolve_call(false)
	check(miss.admitted == 0 and miss.taya == 0 and miss.thrower == 2, "Denying does not overrule a confirmed tag.")
	miss.phase = Match.Phase.RETRIEVE
	miss.can_up = false
	miss.slipper = Vector2(560, 240)
	miss.has_slipper = false
	miss.runners[0].position = Match.CAN
	miss._retrieve(Match.RESET_TIME)
	check(miss.can_up, "Kaidto can reset the fallen can as taya.")
	miss.runners[2].position = Match.CAN + Vector2(17, 0)
	miss._retrieve(0.0)
	check(miss.taya == 0, "The brief post-reset warning prevents an instant tag.")
	miss._retrieve(Match.TAG_GRACE)
	check(miss.taya == 2 and miss.thrower == 0, "Kaidto can tag an NPC and return to throwing.")
	miss.remaining = 0.01
	advance(miss, 1)
	check(miss.phase == Match.Phase.OVER, "The clock ends the round.")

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
	var barrio_player: Node2D = world.get_node("Player")
	var menu := world.get_node("PlaymateMenu")
	var start := barrio_player.position
	var playmates := world.get_node("Playmates").get_children()
	barrio_player.global_position = playmates[0].global_position
	var actions := world.find_child("ActionButtons", true, false) as ActionButtons
	actions.interact_button.pressed.emit()
	check(paused and menu.actor == playmates[0], "The HUD Interact button opens one menu for the nearby playmate.")
	choose(menu, "Talk")
	check(not paused and recruiter.roster.is_empty() and not playmates[0].is_invited, "Talking resumes exploration and leaves the playmate uninvited.")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	world.get_viewport().push_input(key)
	check(paused and menu.actor == playmates[0], "E opens the same menu.")
	choose(menu, "Play")
	choose(menu, "Back")
	choose(menu, "Close")
	check(not paused and recruiter.roster.is_empty(), "Backing out does not recruit anyone.")
	var cycle := world.get_node("DayNightCycle")
	cycle.set_time(13.0)
	barrio_player.interact()
	choose(menu, "Play")
	choose(menu, "Taguan")
	check(not paused and menu.overlay == null and not playmates[0].is_invited, "Daytime Taguan uses the existing speech without opening another menu.")
	for kid in playmates.slice(0, 2):
		barrio_player.global_position = kid.global_position
		barrio_player.interact()
		choose(menu, "Play")
		choose(menu, "Tumbang Preso")
		check(not paused and menu.overlay == null and recruiter.roster.has(kid), "Selecting Tumbang Preso invites the friend and resumes exploration.")
	check(recruiter.roster.size() == 2, "Tumbang recruits two barrio playmates.")
	check(world.get_node("AgawanRecruitment").roster.is_empty(), "Tumbang has its own roster.")
	barrio_player.interact()
	choose(menu, "Play")
	choose(menu, "Start Tumbang Preso")
	barrio_player.position = start
	var screen: Node = recruiter.court_screen
	check(is_instance_valid(screen) and paused, "The Start button opens Tumbang and pauses exploration.")
	if not is_instance_valid(screen):
		quit(1)
		return
	await process_frame
	await process_frame
	check(screen.stage == screen.Stage.LIVE, "One Start action opens Tumbang in its playable state.")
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
	check(screen.game.phase == Match.Phase.AIM, "Clicking the court without pulling back does not launch.")
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.pressed = true
	touch.position = origin
	screen.board.gui_input.emit(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = origin - (Match.CAN - screen.game.runners[0].position) / Match.THROW_SCALE * screen.court.scale.x
	screen.board.gui_input.emit(drag)
	check(screen.court.aim.length() > 12.0, "Touch drag shows the aim preview.")
	var planted: Vector2 = screen.game.runners[0].position
	screen.stick.movement_vector = Vector2.RIGHT
	screen._physics_process(1.0 / 60.0)
	check(screen.game.runners[0].position == planted, "The thrower stands still while the aiming finger is down.")
	screen.stick.movement_vector = Vector2.ZERO
	var cancel := InputEventScreenTouch.new()
	cancel.index = touch.index
	cancel.canceled = true
	cancel.position = drag.position
	screen.board.gui_input.emit(cancel)
	check(screen.game.phase == Match.Phase.AIM and screen.court.aim == Vector2.ZERO, "Cancelled touches clear aim without launching.")
	screen.board.gui_input.emit(touch)
	screen.board.gui_input.emit(drag)
	touch.pressed = false
	touch.position = drag.position
	screen.board.gui_input.emit(touch)
	check(screen.game.phase == Match.Phase.FLIGHT, "Releasing a touch drag launches the slipper.")
	advance(screen.game, 40)
	check(screen.game.scores == [1, 0], "The court drag can hit the can.")
	screen._pause()
	check(screen.stage == screen.Stage.PAUSE, "Pause opens the round menu.")
	screen._pause()
	screen.game.can_up = true
	screen.game.runners[0].position = Vector2(500, 260)
	screen.game.runners[2].position = Vector2(526, 260)
	screen.game._retrieve(0.0)
	check(screen.stage == screen.Stage.DECISION, "The honesty dialog opens from game contact.")
	screen._answer(true)
	check(screen.game.taya == 0, "Admitting the tag changes the player's role.")
	screen.game.remaining = 0.01
	screen.game.tick(0.02, Vector2.ZERO)
	check(screen.stage == screen.Stage.RESULTS, "The match displays results when the clock runs out.")
	var data := WorldCheckpoint.read(session.save_path)
	check(data.get("tumbang_gmrc", {}).get("honesty") == 5, "Honesty reward is saved when the round ends.")
	check(data.get("tumbang_gmrc", {}).get("sportsmanship") == 5, "Sportsmanship is saved alongside honesty.")
	screen._leave()
	await process_frame
	check(not paused and barrio_player.position.distance_to(start) < 3.0, "Returning preserves the player's barrio location.")
	recruiter.totals.honesty = 0
	check(WorldCheckpoint.restore(world, data) and recruiter.totals.honesty == 5, "Reload restores Tumbang GMRC totals.")
	data.erase("tumbang_gmrc")
	check(WorldCheckpoint.valid(data), "Older checkpoints remain valid.")
	cycle.set_time(20.0)
	barrio_player.global_position = playmates[0].global_position
	barrio_player.interact()
	choose(menu, "Play")
	choose(menu, "Taguan")
	check(not paused and menu.overlay == null and playmates[0].is_invited, "Selecting Taguan at night immediately invites the friend.")
	session.return_to_menu()
	await scene_changed
	DirAccess.remove_absolute(session.save_path)
	session.save_path = original_path
	print("TUMBANG PRESO: %d failures" % failures)
	quit(int(failures > 0))

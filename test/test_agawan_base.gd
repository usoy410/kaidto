extends SceneTree

const Match = preload("res://scenes/minigames/agawan/agawan_match.gd")
const NAMES: Array[String] = ["Kaidto", "Maya", "Carla", "Jun-jun", "Carlo", "Mang Bert"]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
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
	rules._resolve_tags()
	check(red.captured and rules.tags[0] == 1, "Tag moves Red to Blue jail.")
	rules.runners[4].position = Match.CAGES[0]
	rules._resolve_objectives()
	check(not red.captured and red.protection > 0, "A teammate can rescue prisoners and prevent instant recapture.")
	rules.command(Match.Order.DEFEND)
	check(rules.order == Match.Order.DEFEND and rules.rally > 0, "Defend command triggers a timed rally.")
	rules.rally = 0.0
	rules.command(Match.Order.RESCUE)
	check(rules.rally == 0.0, "Changing orders respects the rally cooldown.")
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
	var player: Node2D = world.get_node("Player")
	var party := world.get_node("Playmates").get_children()
	for resident in world.get_node("BarrioLife").residents:
		if resident.greeting_name == "Mang Bert": party.append(resident)
	var start := player.position
	for actor in party:
		player.global_position = actor.global_position
		recruiter.button.pressed.emit()
	check(recruiter.roster.size() == 5, "Barrio invitation entry recruits four kids and Mang Bert.")
	player.position = start
	recruiter.button.pressed.emit()
	var screen: Node = recruiter.court_screen
	check(is_instance_valid(screen) and paused, "The Start button opens the rules and pauses the barrio.")
	if not is_instance_valid(screen):
		quit(1)
		return
	await process_frame
	await process_frame
	check(screen.court.scale.x > 0.0 and screen.root_ui.size.x > 0.0, "Court HUD fits the game viewport.")
	screen._start()
	check(screen.stage == screen.Stage.COUNTDOWN, "Rules start a countdown.")
	screen.countdown = 0.0
	await physics_frame
	await physics_frame
	var shortcut := InputEventKey.new()
	shortcut.physical_keycode = KEY_Q
	shortcut.pressed = true
	root.push_input(shortcut)
	check(screen.orders.visible, "Q opens the tactical command wheel.")
	shortcut = InputEventKey.new()
	shortcut.physical_keycode = KEY_2
	shortcut.pressed = true
	root.push_input(shortcut)
	check(screen.state.order == Match.Order.DEFEND and not screen.orders.visible, "Keyboard selection issues a team order.")
	screen._pause()
	var paused_time: float = screen.state.time_left
	await physics_frame
	await physics_frame
	check(screen.stage == screen.Stage.PAUSED and screen.state.time_left == paused_time, "Pause stops the court clock.")
	screen._pause()
	screen.state._finish(0)
	screen._return()
	await process_frame
	check(not paused and player.position.distance_to(start) < 3.0, "Results return to the same barrio location.")
	var data := WorldCheckpoint.read(session.save_path)
	check(data.get("agawan_gmrc", {}).get("cooperation") == 10, "Match rewards are saved with the barrio checkpoint.")
	data.erase("agawan_gmrc")
	check(WorldCheckpoint.valid(data), "Existing checkpoints remain valid.")
	session.return_to_menu()
	await scene_changed
	DirAccess.remove_absolute(session.save_path)
	session.save_path = original_path
	print("AGAWAN BASE: %d failures" % failures)
	quit(int(failures > 0))

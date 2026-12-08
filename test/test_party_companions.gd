extends SceneTree

const MAP := preload("res://scenes/world/barrio_map/barrio_map.tscn")

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if ok: return
	failures += 1
	push_error(message)

func run() -> void:
	var world := MAP.instantiate()
	root.add_child(world)
	current_scene = world
	await physics_frame
	await physics_frame

	var player := world.get_node("Player") as Player
	player.set_physics_process(false)
	var kids := world.get_node("Playmates").get_children()
	var first := kids[0] as Playmate
	var second := kids[1] as Playmate
	var lino: BarrioResident
	for resident in world.get_node("BarrioLife").residents:
		if resident.party_playmate: lino = resident
	check(is_instance_valid(lino), "Lino is available to join the party.")
	if lino == null:
		quit(1)
		return
	var tumbang := world.get_node("TumbangRecruitment")
	var companions := world.get_node("PartyCompanions") as PartyCompanions
	var group: Array[Node2D] = [first, second, lino]
	player.global_position = Vector2(130, -490)
	player.facing_direction = Direction8.FacingDirection.EAST
	first.global_position = Vector2(78, -470)
	second.global_position = Vector2(73, -525)
	lino.global_position = Vector2(44, -478)
	check(companions.invite(first), "A friend can join the shared party.")
	check(companions.invite(lino), "Lino can join the shared party.")
	check(not companions.invite(first), "A duplicate invitation never adds another slot.")
	check(companions.invite(second), "A second playmate can join the shared party.")

	# Walk along the open south edge of the north court.
	for i in 150:
		player.global_position.x += 2.0
		await physics_frame
	for i in 115:
		await physics_frame
	check(companions._following.size() == 3, "The shared party has one companion per friend.")
	for member in group:
		check(companions.is_following(member), "Invited friend follows the player: " + str(member.name))
		check(member.global_position.distance_to(player.global_position) < 105.0, "Invited friend catches up: " + str(member.name))
		check(member.global_position.distance_to(player.global_position) > 22.0, "Invited friend leaves walking space: " + str(member.name))
	check(first.global_position.distance_to(second.global_position) > 25.0, "Companions use separate positions.")

	# The middle court rock blocks a direct line between the follower and its slot.
	player.global_position = Vector2(240, -632)
	first.global_position = Vector2(65, -652)
	var space := player.get_world_2d().direct_space_state
	check(not PlaymatePathPlanner.is_segment_clear(first.global_position, Vector2(196, -655), space), "The rock blocks the direct companion route.")
	for i in 160:
		await physics_frame
	check(first.global_position.x > 163 and first.global_position.distance_to(player.global_position) < 85.0, "The companion takes a detour around the rock.")

	# Stand facing an uninvited friend with the recruited group gathered behind.
	var newcomer := kids[2] as Playmate
	newcomer.global_position = player.global_position + Vector2(53, 0)
	player.interact()
	var menu := world.get_node("PlaymateMenu")
	check(menu.actor == newcomer, "A nearby recruit takes priority over companions.")
	if menu.actor == newcomer:
		menu._invite()
		check(companions.has_member(newcomer) and is_instance_valid(menu.overlay) and paused, "Inviting a new friend keeps the Play menu open.")
		if is_instance_valid(menu.overlay):
			check(menu.content.get_child(0).text == "Play" and menu.content.get_child(1).text.contains("5/6"), "The Play menu shows the updated party count.")
	menu._close()

	first.is_invited = true
	for i in 18:
		await physics_frame
	check(not companions.is_following(first) and not first.wander_controller.party_following, "A Taguan invitation keeps its own movement behavior.")
	check(companions.is_following(lino) and companions.is_following(second), "Other minigame companions keep following.")

	check(tumbang.start_match(), "A complete Tumbang Preso party can start normally.")
	var before := second.global_position
	for i in 25:
		await physics_frame
	check(second.global_position == before, "The barrio party pauses while a match is open.")
	if is_instance_valid(tumbang.court_screen):
		tumbang.court_screen.game.finished.emit()
		tumbang.court_screen._leave()
	check(companions.members().is_empty() and companions._following.is_empty(), "Ending the game immediately clears the party and its followers.")
	check(not first.is_invited and not first.wander_controller.party_following and not second.wander_controller.party_following, "The children stop following through both movement systems.")
	check(lino._party_speed == 0.0, "Lino resumes his resident movement.")
	world.free()
	await process_frame
	print("PARTY COMPANIONS: %d failures" % failures)
	quit(int(failures > 0))

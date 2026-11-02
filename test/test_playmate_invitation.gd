extends SceneTree

## Automated Headless Test Suite for Playmate Proximity Invitations & Taguan Integration
##
## Validates:
## 1. Playmate proximity detection (PromptBadge visibility and text updates).
## 2. Inviting playmates via [E] / Player.interact().
## 3. Playmate speech bubble dialogue response upon invitation.
## 4. Multi-friend tracking inside TaguanMatchCoordinator.
## 5. Direct game launch and participant assembly from active Base Tree.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const CoordinatorScript = preload("res://scenes/minigames/taguan/taguan_match_coordinator.gd")
const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")


func _init() -> void:
	print("\n--- Running Playmate Proximity Invitations Verification ---\n")

	var world := Node2D.new()
	root.add_child(world)

	# 1. Instantiate Player
	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	assert(player_scene != null, "Failed to load player.tscn")
	var player: Node = player_scene.instantiate()
	player.name = "Player"
	player.position = Vector2(0, 0)
	player.global_position = player.position
	world.add_child(player)
	player._ready()

	# 2. Instantiate Playmate (Jun-jun)
	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	assert(playmate_scene != null, "Failed to load playmate.tscn")
	var junjun: Node = playmate_scene.instantiate()
	junjun.position = Vector2(100, 0)
	junjun.global_position = junjun.position
	world.add_child(junjun)
	junjun._ready()
	junjun.archetype = PlaymateScript.Archetype.JUN_JUN

	assert(junjun.interactor != null, "PlaymateInteractor child node missing on Jun-jun")
	assert(junjun.interactor.is_invited == false, "Jun-jun should start uninvited")
	assert(junjun.wander_controller != null, "PlaymateWanderController child node missing on Jun-jun")
	assert(junjun.collision_layer == 2, "Playmate collision_layer should be 2 to avoid blocking player")
	print("[PASS] Test 1: Playmate scene instantiated with interactor and wander controller")

	# 3. Proximity Prompt Detection
	# Simulate Player walking into Jun-jun's interaction area
	junjun.interactor._on_body_entered(player)
	assert(junjun.interactor.prompt_badge.visible == true, "Prompt badge should become visible on approach")
	assert(junjun.interactor.prompt_badge.text == "[E] Yayain si Jun-jun", "Expected '[E] Yayain si Jun-jun' prompt")
	print("[PASS] Test 2: Player approach triggers '[E] Yayain si Jun-jun' prompt")

	# 4. Invite Playmate via Interact
	var invite_emitted := [false]
	junjun.interactor.playmate_invited.connect(func(pm: Variant) -> void: invite_emitted[0] = true)

	player.interact()

	assert(invite_emitted[0] == true, "playmate_invited signal was not emitted")
	assert(junjun.is_invited == true, "Jun-jun.is_invited should be true after interaction")
	assert(junjun.interactor.dialogue_badge.visible == true, "Dialogue badge should show speech bubble")
	assert(junjun.interactor.dialogue_badge.text.contains("Taguan"), "Jun-jun dialogue should mention Taguan")
	assert(junjun.interactor.prompt_badge.text == "[E] Kausapin si Jun-jun", "Prompt should update to '[E] Kausapin si Jun-jun'")
	print("[PASS] Test 3: Interacting invites playmate and shows authentic dialogue speech bubble")

	# 5. Coordinator Integration & Multi-Playmate Assembly
	var coord_scene: PackedScene = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn")
	var coordinator = coord_scene.instantiate()
	world.add_child(coordinator)
	coordinator._ready()

	# Add Carlo
	var carlo: Node = playmate_scene.instantiate()
	carlo.position = Vector2(200, 0)
	carlo.global_position = carlo.position
	world.add_child(carlo)
	carlo._ready()
	carlo.archetype = PlaymateScript.Archetype.CARLO

	# Add Maya
	var maya: Node = playmate_scene.instantiate()
	maya.position = Vector2(300, 0)
	maya.global_position = maya.position
	world.add_child(maya)
	maya._ready()
	maya.archetype = PlaymateScript.Archetype.MAYA

	# 6. Normal NPC Pause & Companion Travel Verification
	# Test A: Uninvited playmate (Carlo) pauses walking when player goes near
	carlo.move_to(Vector2(250, 0))
	assert(carlo.has_target == true, "Carlo should initially have walk target")
	player.global_position = carlo.global_position + Vector2(25.0, 0.0)
	player.position = player.global_position
	carlo.wander_controller._process_uninvited_behavior(0.016)
	assert(carlo.wander_controller.is_paused_near_player == true, "Carlo should pause walking when player is near (<45px)")
	assert(carlo.has_target == false, "Carlo movement should halt when paused near player")

	# Test B: Invited playmate (Jun-jun) travels with player when player moves ahead
	player.global_position = Vector2(260, 0)
	player.position = player.global_position
	junjun.wander_controller._process_invited_behavior(0.016)
	assert(junjun.has_target == true, "Jun-jun should travel with player when player moves ahead (>80px)")
	assert(junjun.target_position.x > junjun.global_position.x, "Jun-jun travel target should follow towards player")

	assert(not junjun.is_sprinting, "Ordinary following does not sprint")
	junjun.wander_controller._peer_check_timer = 100.0
	player.position = junjun.position + Vector2(300,0)
	player.velocity = Vector2(200,0)
	junjun.wander_controller._process_invited_behavior(0.016)
	assert(junjun.is_sprinting, "Catch-up sprint only when player is running far ahead")
	player.velocity = Vector2.ZERO
	junjun.wander_controller._process_invited_behavior(0.016)
	assert(not junjun.is_sprinting, "Companions stop sprinting when player stops")

	# Test C: Invited playmate halts movement when close to player (<50px) to not crowd
	player.global_position = junjun.global_position + Vector2(30.0, 0.0)
	player.position = player.global_position
	junjun.wander_controller._process_invited_behavior(0.016)
	assert(junjun.wander_controller.is_paused_near_player == true, "Jun-jun should pause walking when close to player (<50px)")
	assert(junjun.has_target == false, "Jun-jun should halt movement so as not to hinder player")
	print("[PASS] Test 4: Uninvited NPC pauses walking when near player; invited playmate travels with player")

	# 7. Peer-to-Peer Invitation Verification
	var invite_peer_success: bool = junjun.wander_controller.try_invite_peer()
	assert(invite_peer_success == true, "try_invite_peer should successfully target an uninvited friend")
	assert(junjun.wander_controller._is_inviting_peer == true, "Playmate should enter inviting peer mode")
	assert(junjun.wander_controller._peer_target != null, "A peer target should be selected")
	assert(not junjun.is_sprinting, "Fetching a friend should use walking speed")
	print("[PASS] Test 5: Peer-to-peer invitation walks toward uninvited friend")

	# Base Tree
	var base_scene: PackedScene = load("res://scenes/objects/taguan/taguan_base_spot.tscn")
	var base_tree: Node = base_scene.instantiate()
	base_tree.position = Vector2(500, 500)
	world.add_child(base_tree)
	base_tree._ready()

	# Designate Base Tree
	base_tree.set_as_active_base()
	coordinator._on_base_selected(base_tree)
	assert(coordinator.active_base == base_tree, "Active base should be set on coordinator")

	# Invite Jun-jun and Carlo via coordinator
	coordinator._on_playmate_invited(junjun)
	coordinator._on_playmate_invited(carlo)
	assert(coordinator.invited_playmates.has(junjun), "Jun-jun should be tracked in invited_playmates")
	assert(coordinator.invited_playmates.has(carlo), "Carlo should be tracked in invited_playmates")

	# 8. Base Tree Match Trigger
	# Player interacts with active base tree to assemble all friends and start match
	coordinator._on_base_tagged(player)

	assert(coordinator.phase == CoordinatorScript.MatchPhase.SETUP)
	coordinator.confirm_series_setup(3)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.MAIBA_TAYA or coordinator.phase == CoordinatorScript.MatchPhase.COUNTING,
		"Match should enter MAIBA_TAYA or COUNTING phase")

	# Complete Maiba Taya selection to advance to COUNTING if still in MAIBA_TAYA
	if coordinator.phase == CoordinatorScript.MatchPhase.MAIBA_TAYA:
		var all_p: Array[Node2D] = [player, junjun, carlo, maya]
		coordinator.start_match(base_tree, junjun, all_p)

	assert(coordinator.phase == CoordinatorScript.MatchPhase.COUNTING, "Match should enter COUNTING phase")
	assert(coordinator.taya != null, "A Taya should be chosen")
	assert(coordinator.hiders.size() >= 3, "All playmates and player should be registered as participants")
	assert(base_tree.is_game_active == true, "Base tree is_game_active should be true")
	print("[PASS] Test 6: Base tree interaction recruits available playmates and launches match")

	world.queue_free()
	print("\n=========================================================")
	print("ALL PLAYMATE INVITATION TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

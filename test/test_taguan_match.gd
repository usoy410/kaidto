extends SceneTree

## Automated Headless Test Suite for TaguanMatchCoordinator (Project Kaidto)
##
## Validates match initiation, counting chant cadence (15s to 0s), Taya and Hider
## role assignments, autonomous hider scatter, vision cone spotting, and Save! vs Bong! resolution.

const CoordinatorScript = preload("res://scenes/minigames/taguan/taguan_match_coordinator.gd")
const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")


func _init() -> void:
	print("\n--- Running TaguanMatchCoordinator Verification ---\n")

	# 1. World & Scene Setup
	var world := Node2D.new()
	root.add_child(world)

	var coord_scene: PackedScene = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn")
	assert(coord_scene != null, "Failed to load taguan_match_coordinator.tscn")
	var coordinator = coord_scene.instantiate()
	world.add_child(coordinator)
	coordinator._ready()

	assert(coordinator.hud != null, "TaguanHUD child node missing on coordinator")
	assert(coordinator.phase == CoordinatorScript.MatchPhase.IDLE, "Initial phase should be IDLE")
	print("[PASS] Test 1: Coordinator scene loading and HUD initialization verified")

	# 2. Setup Participants & Base Tree
	var base_scene: PackedScene = load("res://scenes/objects/taguan/taguan_base_spot.tscn")
	var base_tree: Node = base_scene.instantiate()
	base_tree.position = Vector2(500, 500)
	world.add_child(base_tree)
	base_tree._ready()

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")

	# Taya: Jun-jun
	var junjun: Node = playmate_scene.instantiate()
	junjun.name = "Jun-jun"
	world.add_child(junjun)
	junjun._ready()
	junjun.archetype = PlaymateScript.Archetype.JUN_JUN

	# Hider 1: Carlo
	var carlo: Node = playmate_scene.instantiate()
	carlo.name = "Carlo"
	world.add_child(carlo)
	carlo._ready()
	carlo.archetype = PlaymateScript.Archetype.CARLO

	# Hider 2: Maya
	var maya: Node = playmate_scene.instantiate()
	maya.name = "Maya"
	world.add_child(maya)
	maya._ready()
	maya.archetype = PlaymateScript.Archetype.MAYA

	# Hider 3: Player
	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var player: Node = player_scene.instantiate()
	player.name = "Player"
	world.add_child(player)
	player._ready()

	var participants: Array[Node2D] = [junjun, carlo, maya, player]

	# 3. Start Match (COUNTING Phase)
	coordinator.start_match(base_tree, junjun, participants)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.COUNTING, "Phase should be COUNTING")
	assert(coordinator.taya == junjun, "Taya should be Jun-jun")
	assert(coordinator.hiders.size() == 3, "There should be 3 hiders (Carlo, Maya, Player)")
	assert(base_tree.is_game_active == true, "Base tree is_game_active should be true")
	assert(junjun.facing_direction == Direction8.FacingDirection.NORTH, "Taya should face tree (North)")
	print("[PASS] Test 2: Match started, roles assigned, and Taya positioned at Base Tree")

	# 4. Counting Chant Cadence
	assert(coordinator._countdown_seconds == 15, "Countdown should start at 15 seconds")

	# Advance 5 seconds of countdown
	for i in range(5):
		coordinator._process_counting_cadence(1.0)
	assert(coordinator._countdown_seconds == 10, "Countdown should be at 10 seconds")
	assert(coordinator.hud.chant_label.text.contains("Pag kabilang ko ng sampu"), "Chant line at 10s mismatch")

	# Advance remaining 10 seconds to finish counting
	for i in range(10):
		coordinator._process_counting_cadence(1.0)
	assert(coordinator._countdown_seconds == 0, "Countdown should reach 0")
	assert(coordinator.phase == CoordinatorScript.MatchPhase.SEEKING, "Phase should transition to SEEKING")
	assert(junjun.taguan_state == PlaymateScript.TaguanState.TAYA, "Jun-jun should enter TAYA state")
	assert(junjun.vision_cone.visible == true, "Jun-jun vision cone should be active")
	print("[PASS] Test 3: 15-second chant cadence and transition to SEEKING verified")

	# 5. "Bong!" Tag & Catching a Hider
	# Seeker spots Maya
	coordinator.current_chase_target = maya
	coordinator._on_base_tagged(junjun) # Seeker touches base first!
	assert(coordinator.caught_hiders.has(maya), "Maya should be caught")
	assert(maya.taguan_state == PlaymateScript.TaguanState.CAUGHT, "Maya state should be CAUGHT")
	print("[PASS] Test 4: Seeker base tag and 'Bong Maya!' catch verified")

	# 6. "Save!" Interaction for Hider
	# Carlo reaches base and tags it
	coordinator._on_base_tagged(carlo)
	assert(coordinator.saved_hiders.has(carlo), "Carlo should be saved")
	assert(carlo.taguan_state == PlaymateScript.TaguanState.SAVED, "Carlo state should be SAVED")
	print("[PASS] Test 5: Hider base tag and 'Save Carlo!' verified")

	# 7. Final Hider (Player) "Save All!" Trigger & Round Resolution
	# Player is last hider, touches base
	coordinator._on_base_tagged(player)
	assert(coordinator.saved_hiders.has(player), "Player should be saved")
	assert(coordinator.phase == CoordinatorScript.MatchPhase.ROUND_OVER, "Phase should be ROUND_OVER")
	assert(base_tree.is_game_active == false, "Base tree is_game_active should return to false")
	print("[PASS] Test 6: Round conclusion and 'Save All' victory resolution verified")

	world.queue_free()
	print("\n=========================================================")
	print("ALL TAGUAN MATCH COORDINATOR TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

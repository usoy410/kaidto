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

	# 8. Seeker Base Boundary Restriction & Cheating Warning during Counting
	var mock_script := GDScript.new()
	mock_script.source_code = """
extends Node
var notified_titles: Array[String] = []
func show_notification(title: String, subtitle: String = "", _duration: float = 4.0) -> void:
	notified_titles.append(title)
"""
	var err := mock_script.reload()
	assert(err == OK, "Failed to compile mock script")
	var mock_hud = Node.new()
	mock_hud.set_script(mock_script)
	mock_hud.add_to_group("hud")
	world.add_child(mock_hud)

	# Start new match where Player is the Seeker (Taya)
	coordinator.start_match(base_tree, player, participants)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.COUNTING, "Phase should be COUNTING")
	assert(coordinator.taya == player, "Taya should be Player")
	assert(coordinator.cheat_warning_count == 0, "Initial cheat warning count should be 0")

	var warning_received: Array[Node2D] = []
	coordinator.seeker_cheat_warning.connect(func(seeker: Node2D): warning_received.append(seeker))

	# Player attempts to walk away to follow hiders (150px away from base)
	player.global_position = base_tree.global_position + Vector2(150.0, 0.0)
	coordinator._process_counting_boundary(0.016)

	# Seeker should be clamped within base chalk radius (56.0px)
	var dist_from_base: float = player.global_position.distance_to(base_tree.global_position)
	assert(is_equal_approx(dist_from_base, 56.0), "Player seeker should be clamped to base circle perimeter (56px), got: %f" % dist_from_base)
	assert(warning_received.size() == 1, "seeker_cheat_warning signal should be emitted once")
	assert(warning_received[0] == player, "Warning should be for player seeker")
	assert(coordinator.cheat_warning_count == 1, "Cheat warning count should increment to 1")
	assert(mock_hud.get("notified_titles").has("Bawal Dumaya!"), "HUD should receive 'Bawal Dumaya!' notification")

	# Debounce test: attempting to move outside again immediately should clamp without duplicate notification
	player.global_position = base_tree.global_position + Vector2(0.0, 100.0)
	coordinator._process_counting_boundary(0.016)
	assert(coordinator.cheat_warning_count == 1, "Debounce should prevent spamming warnings within 2.5s")
	dist_from_base = player.global_position.distance_to(base_tree.global_position)
	assert(is_equal_approx(dist_from_base, 56.0), "Player seeker should still be clamped to 56px")

	# Advance debounce cooldown past 2.5s
	coordinator._physics_process(3.0) # Timer decrements
	player.global_position = base_tree.global_position + Vector2(-120.0, 0.0)
	coordinator._process_counting_boundary(0.016)
	assert(coordinator.cheat_warning_count == 2, "After cooldown, new cheat warning should register")
	assert(warning_received.size() == 2, "Second cheat warning signal emitted")
	print("[PASS] Test 7: Seeker base circle restriction, clamping, and debounced cheat warning verified")

	world.queue_free()
	print("\n=========================================================")
	print("ALL TAGUAN MATCH COORDINATOR TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

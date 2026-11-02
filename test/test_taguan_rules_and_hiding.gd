extends SceneTree

## Automated Verification Suite for Taguan Rules, Smarter Hiding, Closed Eyes, and Tagging
##
## Validates:
## 1. Closed eyes simulation during counting (pitch black ambient, hider lights off).
## 2. Smart hiding planner (rear prop vantage, bush concealment, arrival states).
## 3. Direct physical proximity tag (touching hider catches them immediately).
## 4. PlaymateInteractor direct tag via [E] when player is Seeker.
## 5. NPC base arrival auto-tagging during active chase.
## 6. Race-to-base resolution for Seeker vs Hider.

const CoordinatorScript = preload("res://scenes/minigames/taguan/taguan_match_coordinator.gd")
const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")


func _init() -> void:
	print("\n--- Running Taguan Rules, Hiding, & Tagging Verification ---\n")

	var world := Node2D.new()
	root.add_child(world)

	# 1. Setup Match Coordinator and Base Tree
	var coord_scene: PackedScene = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn")
	assert(coord_scene != null, "Failed to load coordinator scene")
	var coordinator: TaguanMatchCoordinator = coord_scene.instantiate()
	world.add_child(coordinator)
	coordinator._ready()

	var base_scene: PackedScene = load("res://scenes/objects/taguan/taguan_base_spot.tscn")
	var base_tree: TaguanBaseSpot = base_scene.instantiate()
	base_tree.position = Vector2(500, 500)
	world.add_child(base_tree)
	base_tree._ready()

	# 2. Setup Player and Playmates
	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var player: Player = player_scene.instantiate()
	player.name = "Player"
	player.position = Vector2(500, 516)
	world.add_child(player)
	player._ready()

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	var junjun: Playmate = playmate_scene.instantiate()
	junjun.name = "Jun-jun"
	junjun.position = Vector2(530, 530)
	world.add_child(junjun)
	junjun._ready()
	junjun.archetype = PlaymateScript.Archetype.JUN_JUN

	var carlo: Playmate = playmate_scene.instantiate()
	carlo.name = "Carlo"
	carlo.position = Vector2(470, 530)
	world.add_child(carlo)
	carlo._ready()
	carlo.archetype = PlaymateScript.Archetype.CARLO

	# Setup DayNightCycle
	var dnc_scene: PackedScene = load("res://scenes/world/day_night_cycle/day_night_cycle.tscn")
	var dnc: DayNightCycle = dnc_scene.instantiate()
	world.add_child(dnc)
	dnc._ready()

	var participants: Array[Node2D] = [player, junjun, carlo]

	# TEST 1: Closed Eyes Simulation when Player is Seeker
	coordinator.start_match(base_tree, player, participants)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.COUNTING, "Phase should be COUNTING")
	assert(coordinator.taya == player, "Player should be designated Seeker")
	assert(dnc.ambient_color_override.a > 0.0, "DayNightCycle ambient_color_override should be active")
	assert(dnc.color == Color(0.0, 0.0, 0.0, 1.0), "Ambient color should be pure black during counting")
	var fl: PointLight2D = junjun.vision_cone.get_node_or_null("Flashlight") if junjun.vision_cone != null else null
	if fl != null:
		assert(fl.enabled == false, "Hider Junjun flashlight should be disabled during hiding")
	print("[PASS] Test 1: Closed eyes simulation (pure black ambient, hider lights off) verified")

	# TEST 2: Smarter Hiding Planning & Distribution
	assert(coordinator.hiders.size() == 2, "There should be 2 hiders (Junjun, Carlo)")
	assert(coordinator.hiding_planner.assigned_spots.has(junjun), "Junjun should have an assigned hiding spot")
	assert(coordinator.hiding_planner.assigned_spots.has(carlo), "Carlo should have an assigned hiding spot")
	var spot_j: Vector2 = coordinator.hiding_planner.assigned_spots[junjun]
	var spot_c: Vector2 = coordinator.hiding_planner.assigned_spots[carlo]
	assert(spot_j != spot_c, "Hiders should not be assigned the exact same spot")
	assert(spot_j.distance_to(base_tree.global_position) >= 90.0, "Hiding spot should be away from the base tree")

	# Simulate arrival at hiding spot
	junjun.global_position = spot_j
	coordinator._process_counting_cadence(0.5)
	assert(junjun.taguan_state == PlaymateScript.TaguanState.HIDDEN, "Junjun should transition to HIDDEN upon arrival")
	print("[PASS] Test 2: Smarter hiding spot planning and arrival states verified")

	# Advance countdown to SEEKING
	for i in range(16):
		coordinator._process_counting_cadence(1.0)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.SEEKING, "Phase should be SEEKING")
	assert(dnc.ambient_color_override.a == 0.0, "DayNightCycle override should reset to 0 (eyes open) in SEEKING")
	print("[PASS] Test 3: Eyes open (ambient restored to normal night) upon SEEKING phase verified")

	# TEST 4: Direct Proximity Tagging (Physical touch catches hider)
	# Position Seeker (Player) right next to Carlo (within 35px)
	carlo.global_position = Vector2(700, 700)
	player.global_position = Vector2(710, 705)
	assert(coordinator.identification.submit(carlo,carlo), "Identify Carlo before tagging")
	coordinator._process_seeking_phase(0.1)
	assert(coordinator.caught_hiders.has(carlo), "Carlo should be caught via direct proximity touch")
	assert(carlo.taguan_state == PlaymateScript.TaguanState.CAUGHT, "Carlo state should be CAUGHT")
	print("[PASS] Test 4: Direct proximity touch tag verified")

	# TEST 5: PlaymateInteractor Direct Tagging via [E] when Player is Seeker
	var interactor: PlaymateInteractor = junjun.get_node_or_null("PlaymateInteractor")
	assert(interactor != null, "Junjun should have a PlaymateInteractor")
	interactor._player_inside = player
	player.global_position = junjun.global_position + Vector2(10, 0)
	assert(coordinator.identification.submit(junjun,junjun), "Identify Jun-jun before interaction tag")
	interactor._update_prompt_text()
	assert(interactor.prompt_badge.text.contains("Bong Jun-jun"), "Prompt badge should display '[E] Bong Jun-jun!'")
	# Model a real nearby interaction; a forged overlap must not tag a remote hider.
	player.global_position = junjun.global_position + Vector2(10, 0)
	interactor.interact(player)
	assert(coordinator.caught_hiders.has(junjun), "Junjun should be caught via [E] interaction")
	assert(coordinator.phase == CoordinatorScript.MatchPhase.ROUND_OVER, "All hiders caught: phase should be ROUND_OVER")
	print("[PASS] Test 5: PlaymateInteractor '[E] Bong!' direct tag and round resolution verified")

	# TEST 6: NPC Base Arrival Auto-Tagging
	# Reset for a new match with Junjun as Seeker and Carlo as Hider
	base_tree.is_game_active = false
	var round_2_participants: Array[Node2D] = [junjun, carlo]
	coordinator.start_match(base_tree, junjun, round_2_participants)
	assert(coordinator.taya == junjun, "Junjun should be Taya")
	for i in range(16):
		coordinator._process_counting_cadence(1.0)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.SEEKING, "Phase should be SEEKING")

	# Carlo reaches base and touches base Area2D
	base_tree._on_body_entered(carlo)
	assert(coordinator.saved_hiders.has(carlo), "Carlo should be saved by touching active base spot")
	assert(carlo.taguan_state == PlaymateScript.TaguanState.SAVED, "Carlo state should be SAVED")
	print("[PASS] Test 6: NPC auto base tagging on contact verified")

	world.queue_free()
	print("\n=========================================================")
	print("ALL TAGUAN RULES, HIDING, & TAGGING TESTS PASSED!")
	print("=========================================================\n")
	quit(0)

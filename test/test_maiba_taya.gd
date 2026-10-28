extends SceneTree

## Automated Headless Test Suite for Maiba Taya Seeker Selection (Project Kaidto)
##
## Validates:
## 1. Algorithmic resolution of palm up vs palm down choices.
## 2. Minority candidate reduction (the unique one(s) remain, majority safe).
## 3. Tie handling (all same or equal 2v2 split results in re-roll).
## 4. UI scene instantiation, buttons, and participant cards.
## 5. Match Coordinator integration: Selecting base launches Maiba Taya,
##    and choosing the unique one assigns Seeker and starts Taguan.

const CoordinatorScript = preload("res://scenes/minigames/taguan/taguan_match_coordinator.gd")
const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const LogicScript = preload("res://scenes/minigames/taguan/maiba_taya_logic.gd")
const HUDScript = preload("res://scenes/minigames/taguan/maiba_taya_hud.gd")


func _init() -> void:
	print("\n--- Running Maiba Taya Seeker Selection Verification ---\n")

	# =========================================================================
	# TEST 1: Logic Referee Verification (Minority vs Majority)
	# =========================================================================
	var p1 := Node2D.new(); p1.name = "Player"
	var p2 := Node2D.new(); p2.name = "Jun-jun"
	var p3 := Node2D.new(); p3.name = "Carlo"
	var p4 := Node2D.new(); p4.name = "Maya"
	var candidates: Array[Node2D] = [p1, p2, p3, p4]

	# 3 Up, 1 Down -> Maya is unique (minority) -> Maya is Taya!
	var choices_1: Dictionary = {
		p1: LogicScript.PALM_UP,
		p2: LogicScript.PALM_UP,
		p3: LogicScript.PALM_UP,
		p4: LogicScript.PALM_DOWN,
	}
	var res_1 := LogicScript.resolve_round(candidates, choices_1)
	assert(res_1.is_resolved == true, "Round 1 should be resolved")
	assert(res_1.seeker == p4, "Maya should be the unique Seeker")
	assert(res_1.remaining.size() == 1 and res_1.remaining[0] == p4, "Only Maya should remain")
	assert(res_1.safe.size() == 3, "3 players should be safe")
	print("[PASS] Test 1: Single unique minority (1 down vs 3 up) selects Seeker directly")

	# 1 Up, 3 Down -> Player is unique (minority) -> Player is Taya!
	var choices_2: Dictionary = {
		p1: LogicScript.PALM_UP,
		p2: LogicScript.PALM_DOWN,
		p3: LogicScript.PALM_DOWN,
		p4: LogicScript.PALM_DOWN,
	}
	var res_2 := LogicScript.resolve_round(candidates, choices_2)
	assert(res_2.is_resolved == true, "Round 2 should be resolved")
	assert(res_2.seeker == p1, "Player should be the unique Seeker")
	print("[PASS] Test 2: Single unique minority (1 up vs 3 down) selects Player as Seeker")

	# =========================================================================
	# TEST 2: Tie and Split Handling
	# =========================================================================
	# All chose UP -> Tie
	var choices_all_up: Dictionary = {
		p1: LogicScript.PALM_UP,
		p2: LogicScript.PALM_UP,
		p3: LogicScript.PALM_UP,
		p4: LogicScript.PALM_UP,
	}
	var res_tie_all := LogicScript.resolve_round(candidates, choices_all_up)
	assert(res_tie_all.is_tie == true, "All up should result in tie")
	assert(res_tie_all.remaining.size() == 4, "All 4 should remain in contention")
	assert(res_tie_all.seeker == null, "No seeker should be selected on tie")

	# 2 Up, 2 Down -> Even split -> Tie / Repeat
	var choices_split: Dictionary = {
		p1: LogicScript.PALM_UP,
		p2: LogicScript.PALM_UP,
		p3: LogicScript.PALM_DOWN,
		p4: LogicScript.PALM_DOWN,
	}
	var res_split := LogicScript.resolve_round(candidates, choices_split)
	assert(res_split.is_tie == true, "2 vs 2 split should result in tie/re-roll")
	assert(res_split.remaining.size() == 4, "All 4 should remain after equal split")
	print("[PASS] Test 3: All-same and equal 2v2 split correctly repeat the round")

	# =========================================================================
	# TEST 3: A 3–2 split retries with all five; a subsequent 4–1 selects the seeker.
	# =========================================================================
	var p5 := Node2D.new(); p5.name = "Tonyo"
	var five_cand: Array[Node2D] = [p1, p2, p3, p4, p5]
	var choices_5: Dictionary = {
		p1: LogicScript.PALM_UP, p2: LogicScript.PALM_UP,
		p3: LogicScript.PALM_UP, p4: LogicScript.PALM_DOWN, p5: LogicScript.PALM_DOWN,
	}
	var res_narrow := LogicScript.resolve_round(five_cand, choices_5)
	assert(not res_narrow.is_resolved and res_narrow.is_tie)
	assert(res_narrow.seeker == null and res_narrow.safe.is_empty(), "Nobody is eliminated on a two-finalist retry")
	assert(res_narrow.remaining == five_cand, "All five retry")
	for candidate in five_cand:
		choices_5[candidate] = 1 - choices_5[candidate]
	var reversed := LogicScript.resolve_round(five_cand, choices_5)
	assert(reversed.is_tie and reversed.remaining == five_cand and reversed.safe.is_empty(), "Both 3–2 orientations retry")
	choices_5[p4] = LogicScript.PALM_DOWN
	var res_final := LogicScript.resolve_round(res_narrow.remaining, choices_5)
	assert(res_final.seeker == p5 and res_final.remaining == [p5])
	assert(res_final.safe == [p1, p2, p3, p4], "Unique choice keeps only the seeker")
	# A reduced pool must retry without reviving players eliminated earlier.
	var p6 := Node2D.new(); var p7 := Node2D.new()
	var p8 := Node2D.new()
	var reduced: Array[Node2D] = [p4, p5, p6, p7, p8]
	var reduced_retry := LogicScript.resolve_round(reduced, {
		p4: 0, p5: 0, p6: 0, p7: 1, p8: 1,
	})
	assert(reduced_retry.is_tie and reduced_retry.remaining == reduced)
	assert(not reduced_retry.remaining.has(p1), "Previously eliminated players must stay out")
	# A larger minority can still progress, keeping the majority out of the circle.
	var seven: Array[Node2D] = [p1, p2, p3, p4, p5, p6, p7]
	var reduction := LogicScript.resolve_round(seven, {p1: 0, p2: 0, p3: 0, p4: 0, p5: 1, p6: 1, p7: 1})
	assert(reduction.remaining == [p5, p6, p7] and reduction.safe == [p1, p2, p3, p4])
	var last := LogicScript.resolve_round(reduction.remaining, {p5: 0, p6: 1, p7: 1})
	assert(last.seeker == p5)
	p6.free(); p7.free(); p8.free()
	print("[PASS] Test 4: Two-finalist retry preserves all candidates; next unique choice selects seeker")

	# =========================================================================
	# TEST 4: UI Scene & Participant Circular Hand Layout
	# =========================================================================
	var circle_scene: PackedScene = load("res://scenes/minigames/taguan/maiba_taya_circle_scene.tscn")
	assert(circle_scene != null, "Failed to load maiba_taya_circle_scene.tscn")
	var maiba_circle: Control = circle_scene.instantiate()
	root.add_child(maiba_circle)
	maiba_circle._ready()

	assert(maiba_circle.btn_palm_down != null, "BtnPalmDown must exist")
	assert(maiba_circle.btn_palm_up != null, "BtnPalmUp must exist")

	maiba_circle.setup_participants(candidates, candidates)
	assert(maiba_circle.hands_pivot.get_child_count() == 4, "Should have 4 radial hand instances for participants")

	# Verify hands start with back_hand texture and point inwards towards center (pointing at each other)
	var first_hand: TextureRect = maiba_circle.hands_pivot.get_child(0).get_node("HandIcon")
	assert(first_hand != null, "HandIcon child must exist")
	assert(first_hand.texture.resource_path.contains("hand_back"), "Hands should start as hand_back")
	# Hand 0 (top, angle = -PI/2): rotation should be approx PI or -PI (facing downwards into center)
	assert(is_equal_approx(abs(first_hand.rotation), PI), "Top hand should point downwards towards circle center")
	var second_hand: TextureRect = maiba_circle.hands_pivot.get_child(1).get_node("HandIcon")
	# Hand 1 (right, angle = 0): rotation should be approx -PI/2 (facing leftwards into center)
	assert(is_equal_approx(second_hand.rotation, -PI * 0.5), "Right hand should point leftwards towards circle center")

	maiba_circle.show_selection_prompt(true, 1)
	assert(maiba_circle.visible == true, "HUD should be visible")
	assert(maiba_circle.choices_bar.visible == true, "Choices buttons must be visible for player candidate")

	maiba_circle.display_round_result(res_1, candidates)
	assert(maiba_circle.subtitle_label.text.contains("Naiba si Maya"), "Subtitle should announce unique candidate")
	print("[PASS] Test 5: MaibaTayaCircleScene displays inward pointing radial hands, palm buttons, and flip outcomes")
	maiba_circle.setup_participants(res_narrow.remaining, five_cand)
	assert(maiba_circle.hands_pivot.get_child_count() == 5, "Everyone returns on the retry")
	maiba_circle.setup_participants(res_final.remaining, five_cand)
	assert(maiba_circle.hands_pivot.get_child_count() == 1, "Only unique finalist remains after a decisive throw")
	for slot in maiba_circle.hands_pivot.get_children():
		assert(res_final.remaining.has(slot.get_meta("participant_node")), "Safe majority must not reappear")
	maiba_circle.show_selection_prompt(false, 2)
	assert(not maiba_circle.choices_bar.visible, "Eliminated player spectates")


	# =========================================================================
	# TEST 5: Match Coordinator Integration
	# =========================================================================
	var world := Node2D.new()
	root.add_child(world)

	var coord_scene: PackedScene = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn")
	var coord: CoordinatorScript = coord_scene.instantiate()
	world.add_child(coord)
	coord._ready()

	# Verify CanvasLayer is on layer 15 (higher than DayNightHUD layer 10) so Maiba Taya is drawn above gameplay HUD
	var canvas_layer: CanvasLayer = coord.get_node("CanvasLayer")
	assert(canvas_layer.layer >= 15, "TaguanMatchCoordinator CanvasLayer must be >= 15 to stay above DayNightHUD")

	var base_scene: PackedScene = load("res://scenes/objects/taguan/taguan_base_spot.tscn")
	var base_tree: Area2D = base_scene.instantiate()
	world.add_child(base_tree)
	base_tree._ready()

	# Add a mock gameplay HUD to verify visibility toggling
	var mock_gameplay_hud := CanvasLayer.new()
	mock_gameplay_hud.add_to_group("hud")
	world.add_child(mock_gameplay_hud)

	# Start Maiba Taya ritual
	coord.start_maiba_taya_selection(base_tree, candidates)
	assert(coord.phase == CoordinatorScript.MatchPhase.MAIBA_TAYA, "Phase should be MAIBA_TAYA")
	assert(coord.maiba_candidates.size() == 4, "Should register 4 initial candidates")
	assert(mock_gameplay_hud.visible == false, "Gameplay HUD should be hidden during Maiba Taya selection")

	# Simulate player clicking Palm Up
	coord._on_maiba_player_choice(LogicScript.PALM_UP)
	# Either resolved or repeated depending on randomized NPC choices
	assert(coord.phase == CoordinatorScript.MatchPhase.MAIBA_TAYA or coord.phase == CoordinatorScript.MatchPhase.COUNTING,
		"Phase should remain MAIBA_TAYA or transition to COUNTING")

	coord.start_match(base_tree, p1, candidates)
	assert(mock_gameplay_hud.visible == true, "Gameplay HUD should be restored when match begins")
	mock_gameplay_hud.queue_free()

	print("[PASS] Test 6: TaguanMatchCoordinator initiates Maiba Taya, hides external HUD, and handles player palm selection")

	# Cleanup
	p1.free(); p2.free(); p3.free(); p4.free(); p5.free()
	maiba_circle.queue_free()
	world.queue_free()

	print("\n=========================================================")
	print("ALL MAIBA TAYA TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

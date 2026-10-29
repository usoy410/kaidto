extends SceneTree

## Automated Headless Test Suite for Taguan Nocturnal Base Selection (Project Kaidto)
##
## Validates:
## 1. Taguan base trees & playmate invitations are unavailable during daytime (13:00).
## 2. Approach prompt shows '(Sa gabi pa ang Taguan)' and interaction is rejected.
## 3. Transition to nocturnal hours (18:00+ / 20:00) enables base selection and invitations.
## 4. Selecting base tree draws chalk ring, notifies HUD, and summons companions to gather.
## 5. Multi-base mutual exclusion across barrio trees.
## 6. Launching Taguan match from active base tree at night.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")
const CoordinatorScript = preload("res://scenes/minigames/taguan/taguan_match_coordinator.gd")


func _init() -> void:
	print("\n--- Running Taguan Nocturnal Base Selection Verification ---\n")

	var map_scene: PackedScene = load("res://scenes/world/barrio_map/barrio_map.tscn")
	assert(map_scene != null, "Failed to load barrio_map.tscn")

	var map: Node2D = map_scene.instantiate()
	root.add_child(map)

	var dnc: DayNightCycle = map.get_node_or_null("DayNightCycle")
	assert(dnc != null, "DayNightCycle missing from barrio_map")

	var player: Player = map.get_node_or_null("Player")
	assert(player != null, "Player missing from barrio_map")

	var spot1: TaguanBaseSpot = map.get_node_or_null("Props/TaguanBaseSpot1")
	assert(spot1 != null, "TaguanBaseSpot1 missing from barrio_map")

	var spot2: TaguanBaseSpot = map.get_node_or_null("Props/TaguanBaseSpot2")
	assert(spot2 != null, "TaguanBaseSpot2 missing from barrio_map")

	var coordinator: TaguanMatchCoordinator = map.get_node_or_null("TaguanMatchCoordinator")
	assert(coordinator != null, "TaguanMatchCoordinator missing from barrio_map")
	coordinator._ready()

	var junjun: Playmate = map.get_node_or_null("Playmates/Junjun")
	assert(junjun != null, "Junjun missing from barrio_map")

	# =========================================================================
	# TEST 1: Daytime Restrictions (Default start: 13:00 / 1:00 PM)
	# =========================================================================
	assert(dnc.is_day() == true, "Initial time (13:00) should be day")
	assert(dnc.is_night() == false, "Initial time (13:00) should not be night")
	assert(spot1.is_night_time() == false, "Spot1 should detect daytime")

	# Walk player into spot1 zone
	spot1._on_body_entered(player)
	assert(spot1.prompt_badge.text == "(Sa gabi pa ang Taguan)", "Expected daytime prompt '(Sa gabi pa ang Taguan)' but got: " + spot1.prompt_badge.text)

	# Interacting during daytime should NOT designate base
	player.interact()
	assert(spot1.is_active_base == false, "Base spot should not activate during daytime")
	assert(coordinator.active_base == null, "Coordinator should have no active base during daytime")
	spot1._on_body_exited(player)
	print("[PASS] Test 1: Daytime base spot interaction rejected; shows '(Sa gabi pa ang Taguan)'")

	# Playmate daytime conversation
	junjun.interactor._on_body_entered(player)
	assert(junjun.interactor.prompt_badge.text == "[E] Kausapin si Jun-jun", "Expected '[E] Kausapin si Jun-jun' during daytime")
	player.interact()
	assert(junjun.is_invited == false, "Playmate should not accept Taguan invite during daytime")
	assert(junjun.interactor.dialogue_badge.text.contains("Sa gabi"), "Playmate dialogue should explain Taguan is played at night")
	junjun.interactor._on_body_exited(player)
	print("[PASS] Test 2: Daytime playmate dialogue reminds player that Taguan is at night")

	# =========================================================================
	# TEST 2: Night Transition & Nocturnal Activation (20:00 / 8:00 PM)
	# =========================================================================
	dnc.set_time(20.0)
	assert(dnc.is_night() == true, "Hour 20:00 should be night")
	assert(spot1.is_night_time() == true, "Spot1 should detect night")

	# Base spot prompt should now invite selection
	spot1._on_body_entered(player)
	assert(spot1.prompt_badge.text == "[E] Gawing Base", "Spot1 prompt at night should be '[E] Gawing Base'")
	spot1._on_body_exited(player)

	# Playmate prompt should now invite to play Taguan
	junjun.interactor._on_body_entered(player)
	assert(junjun.interactor.prompt_badge.text == "[E] Yayain si Jun-jun", "Playmate prompt at night should be '[E] Yayain si Jun-jun'")
	print("[PASS] Test 3: Nighttime transition enables base selection and Taguan playmate invites")

	# =========================================================================
	# TEST 3: Nighttime Playmate Recruitment & Companion Travel
	# =========================================================================
	player.interact()
	assert(junjun.is_invited == true, "Jun-jun should accept Taguan invitation at night")
	assert(coordinator.invited_playmates.has(junjun), "Jun-jun should be registered in coordinator.invited_playmates")
	junjun.interactor._on_body_exited(player)
	print("[PASS] Test 4: Inviting playmate at night succeeds and tracks companion")

	# =========================================================================
	# TEST 4: Choosing the Base Tree at Night
	# =========================================================================
	spot1._on_body_entered(player)
	player.interact()

	assert(spot1.is_active_base == true, "Spot 1 should now be the active Taguan base")
	assert(coordinator.active_base == spot1, "Coordinator active base should be Spot 1")
	assert(spot1.prompt_badge.text == "★ Base ng Taguan", "Prompt should update to active status")
	print("[PASS] Test 5: Choosing base tree at night activates Spot 1 with chalk ring")

	# =========================================================================
	# TEST 5: Base Tree Mutual Exclusion (Switching from Spot 1 to Spot 2)
	# =========================================================================
	spot1._on_body_exited(player)
	spot2._on_body_entered(player)
	player.interact()

	assert(spot2.is_active_base == true, "Spot 2 should become active base")
	assert(spot1.is_active_base == false, "Spot 1 should be deactivated automatically")
	assert(coordinator.active_base == spot2, "Coordinator active base should update to Spot 2")
	print("[PASS] Test 6: Switching base tree preserves mutual exclusion across barrio trees")

	# =========================================================================
	# TEST 6: Base Tree Gathering & Match Launch
	# =========================================================================
	# Switch back to spot1 and start game
	spot2._on_body_exited(player)
	spot1._on_body_entered(player)
	player.interact() # selects spot1

	# Process a tick for wander controller gathering
	junjun.wander_controller._process_invited_behavior(0.016)
	assert(junjun.has_target == true, "Jun-jun should navigate towards designated base tree")

	# Interacting with only 1 invited playmate should reject starting (needs at least 2 playmates for Maiba Taya)
	player.interact()
	assert(coordinator.phase == CoordinatorScript.MatchPhase.IDLE, "Match should not start with only 1 invited playmate")

	# Invite second playmate (Carlo) so there are enough participants for Maiba Taya
	var carlo: Playmate = map.get_node_or_null("Playmates/Carlo")
	assert(carlo != null, "Carlo missing from barrio_map")
	coordinator._on_playmate_invited(carlo)
	carlo.is_invited = true

	# Now interact on active base starts the match
	player.interact()
	assert(coordinator.phase == CoordinatorScript.MatchPhase.SETUP)
	coordinator.confirm_series_setup(3)
	assert(coordinator.phase == CoordinatorScript.MatchPhase.MAIBA_TAYA or coordinator.phase == CoordinatorScript.MatchPhase.COUNTING,
		"Match should enter MAIBA_TAYA or COUNTING phase")

	# Complete Maiba Taya selection to advance to COUNTING if in MAIBA_TAYA
	if coordinator.phase == CoordinatorScript.MatchPhase.MAIBA_TAYA:
		var all_p: Array[Node2D] = [player, junjun, carlo]
		coordinator.start_match(spot1, junjun, all_p)

	assert(coordinator.phase == CoordinatorScript.MatchPhase.COUNTING, "Match should enter COUNTING phase")
	assert(coordinator.active_base == spot1, "Match should use active base spot 1")
	assert(spot1.is_game_active == true, "Spot 1 is_game_active should be true")
	print("[PASS] Test 7: Active base tree interaction launches Taguan match")

	map.queue_free()
	print("\n=========================================================")
	print("ALL TAGUAN NOCTURNAL BASE TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

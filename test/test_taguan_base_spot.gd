extends SceneTree

## Automated Headless Test Suite for TaguanBaseSpot (Project Kaidto)
##
## Validates interactive base tree selection with [E] / Interact button,
## multi-base mutual exclusion, chalk ring rendering flag, and in-game "Save!" tags.

const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")


func _init() -> void:
	print("\n--- Running TaguanBaseSpot Verification ---\n")

	# 1. Scene Loading & Hierarchy inside a 2D World
	var world := Node2D.new()
	root.add_child(world)

	var spot_scene: PackedScene = load("res://scenes/objects/taguan/taguan_base_spot.tscn")
	assert(spot_scene != null, "Failed to load taguan_base_spot.tscn")

	var spot_a: Node = spot_scene.instantiate()
	spot_a.name = "BaseTree_Mango"
	world.add_child(spot_a)

	var spot_b: Node = spot_scene.instantiate()
	spot_b.name = "BaseTree_Acacia"
	spot_b.position = Vector2(300, 0)
	world.add_child(spot_b)

	assert(spot_a.get_node_or_null("CollisionShape2D") != null, "CollisionShape2D missing on Spot A")
	assert(spot_a.get_node_or_null("PromptBadge") != null, "PromptBadge missing on Spot A")
	assert(spot_a.is_active_base == false, "Spot A should initially be unselected")
	assert(spot_b.is_active_base == false, "Spot B should initially be unselected")
	print("[PASS] Test 1: Base spot scene loading, nodes, and initial states verified")

	# 2. Player Proximity & Interaction via Player Scene
	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	assert(player_scene != null, "Failed to load player.tscn")
	var player: Node = player_scene.instantiate()
	world.add_child(player)

	# Simulate Player entering Tree A zone
	spot_a._on_body_entered(player)
	assert(spot_a._player_inside == player, "Player not registered inside Spot A")
	assert(spot_a.prompt_badge.text == "[E] Gawing Base", "Expected '[E] Gawing Base' prompt")

	# 3. Designate Tree A via Interact
	var selected_events := [null]
	spot_a.base_selected.connect(func(spot: Variant) -> void: selected_events[0] = spot)

	# Trigger Player interact
	player.interact()

	assert(selected_events[0] == spot_a, "base_selected signal was not emitted for Spot A")
	assert(spot_a.is_active_base == true, "Spot A should now be the active base")
	assert(spot_a.prompt_badge.text == "★ Base ng Taguan", "Prompt text should update to active status")
	print("[PASS] Test 2: Interactive tree designation with [E] verified")

	# 4. Multi-Tree Coordination (Choosing Tree B deactivates Tree A)
	# Player leaves Tree A and enters Tree B
	spot_a._on_body_exited(player)
	assert(spot_a._player_inside == null, "Player should have exited Spot A")

	spot_b._on_body_entered(player)
	assert(spot_b.is_active_base == false, "Spot B should still be unselected")
	assert(spot_b.prompt_badge.text == "[E] Gawing Base", "Spot B prompt should offer selection")

	# Player interacts with Tree B to make it the new base
	var selected_b := [null]
	spot_b.base_selected.connect(func(spot: Variant) -> void: selected_b[0] = spot)
	player.interact()

	assert(selected_b[0] == spot_b, "base_selected signal was not emitted for Spot B")
	assert(spot_b.is_active_base == true, "Spot B should now be the active base")
	assert(spot_a.is_active_base == false, "Spot A should have been automatically deactivated")
	print("[PASS] Test 3: Multi-tree switching and mutual exclusion verified")

	# 5. In-Game Taguan "Save!" Interaction
	spot_b.is_game_active = true
	assert(spot_b.prompt_badge.text == "[E] Save!", "Active game prompt should display '[E] Save!'")

	var tagged_events := [null]
	spot_b.base_tagged.connect(func(actor: Variant) -> void: tagged_events[0] = actor)

	player.interact()
	assert(tagged_events[0] == player, "base_tagged signal not emitted for Save! interaction")
	print("[PASS] Test 4: Active game 'Save!' interaction verified")

	world.queue_free()
	print("\n=========================================================")
	print("ALL TAGUAN BASE SPOT TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

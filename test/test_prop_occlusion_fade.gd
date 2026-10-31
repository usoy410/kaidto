extends SceneTree

## Automated Headless Test Suite for Prop Occlusion Dynamic Opacity Fading (GitHub Issue #3)
##
## Verifies:
## 1. Reusable PropOcclusionArea2D component initialization, parameters, and character filtering.
## 2. TreeLarge scene integration, upper canopy occlusion area, and smooth Tweening (<= 0.2s) to alpha ~0.45 and return to 1.0.
## 3. House scene integration, roof/wall occlusion area, and alpha modulation on entry/exit.
## 4. HouseNipa scene integration and alpha modulation on entry/exit.
## 5. Multi-character tracking: prop stays faded until all characters exit the upper occluding zone.
## 6. Tree-exited / despawn resilience: if an occluded character despawns, opacity resets cleanly.
## 7. Rejection of non-character bodies (e.g. StaticBody2D obstacles).


func _init() -> void:
	_run_tests()


func _run_tests() -> void:
	print("--- Running Prop Occlusion Opacity Fading Verification ---")

	var world := Node2D.new()
	root.add_child(world)

	# Allow 1 frame for initial engine setup
	await process_frame

	# -------------------------------------------------------------------------
	# TEST 1: Reusable Component Initialization & Character Detection
	# -------------------------------------------------------------------------
	print("\n[TEST 1] Reusable PropOcclusionArea2D Component Defaults")
	var occ_area := PropOcclusionArea2D.new()
	world.add_child(occ_area)
	await process_frame

	assert(is_equal_approx(occ_area.occluded_alpha, 0.45), "Default occluded_alpha should be 0.45")
	assert(is_equal_approx(occ_area.default_alpha, 1.0), "Default default_alpha should be 1.0")
	assert(occ_area.fade_duration <= 0.2, "Fade duration must be <= 0.2s per acceptance criteria")
	assert(occ_area.collision_layer == 0, "Occlusion area collision_layer should be 0 (no physics blocking)")
	assert(occ_area.collision_mask == 3, "Occlusion area collision_mask should be 3 (detects CharacterBody2D layer 1 & 2)")

	# Character detection checks
	var dummy_char := CharacterBody2D.new()
	assert(occ_area.is_character(dummy_char) == true, "CharacterBody2D must be recognized as a character")

	var dummy_static := StaticBody2D.new()
	assert(occ_area.is_character(dummy_static) == false, "StaticBody2D must NOT be recognized as a character")

	var dummy_grouped := Node2D.new()
	dummy_grouped.add_to_group("characters")
	assert(occ_area.is_character(dummy_grouped) == true, "Nodes in 'characters' group must be recognized")

	dummy_char.queue_free()
	dummy_static.queue_free()
	dummy_grouped.queue_free()
	occ_area.queue_free()
	print("  [PASS] Component defaults and character recognition verified")

	# -------------------------------------------------------------------------
	# TEST 2: TreeLarge Scene Canopy Occlusion & Opacity Tweening
	# -------------------------------------------------------------------------
	print("\n[TEST 2] TreeLarge Scene Canopy Occlusion")
	var tree_scene: PackedScene = load("res://scenes/objects/trees/tree_large.tscn")
	assert(tree_scene != null, "Failed to load tree_large.tscn")

	var tree: TreeLarge = tree_scene.instantiate()
	world.add_child(tree)
	# Manual signal suite; real overlaps are covered by integration tests.
	tree.occlusion_area.monitoring = false

	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	assert(player_scene != null, "Failed to load player.tscn")
	var player: Player = player_scene.instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	await process_frame

	assert(tree.occlusion_area != null, "TreeLarge must have an occlusion_area reference")
	assert(tree.occlusion_area is PropOcclusionArea2D, "TreeLarge occlusion_area must be PropOcclusionArea2D")
	assert(tree.occlusion_area.get_node_or_null("CollisionShape2D") != null, "TreeLarge occlusion area must have CollisionShape2D")
	assert(is_equal_approx(tree.sprite.modulate.a, 1.0), "Tree sprite must initially have alpha 1.0")

	# Simulate player entering canopy zone
	player.global_position = tree.global_position + Vector2(0, -100)
	tree.occlusion_area._on_body_entered(player)
	assert(tree.occlusion_area.is_occluded == true, "Tree should be marked occluded upon player entry")
	assert(tree.occlusion_area.get_fade_tween() != null, "Active fade tween must be running on entry")

	await tree.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(tree.sprite.modulate.a, 0.45), "Tree sprite alpha should tween to 0.45 upon character entry")
	print("  [PASS] Character entry fades tree sprite to alpha 0.45 via smooth Tween")

	# Simulate player exiting canopy zone
	tree.occlusion_area._on_body_exited(player)
	assert(tree.occlusion_area.is_occluded == false, "Tree should be unoccluded when character exits")
	assert(tree.occlusion_area.get_fade_tween() != null, "Active fade tween must be running on exit")

	await tree.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(tree.sprite.modulate.a, 1.0), "Tree sprite alpha should return to 1.0 upon exit")
	print("  [PASS] Character exit smoothly returns tree sprite to alpha 1.0 via Tween")

	tree.queue_free()

	# -------------------------------------------------------------------------
	# TEST 3: House Scene Roof/Wall Occlusion & Opacity Tweening
	# -------------------------------------------------------------------------
	print("\n[TEST 3] House Scene Occlusion")
	var house_scene: PackedScene = load("res://scenes/objects/house/house.tscn")
	assert(house_scene != null, "Failed to load house.tscn")

	var house: House = house_scene.instantiate()
	world.add_child(house)
	# Manual signal suite; real overlaps are covered by integration tests.
	house.occlusion_area.monitoring = false
	await process_frame

	assert(house.occlusion_area != null, "House must have an occlusion_area reference")
	assert(house.occlusion_area is PropOcclusionArea2D, "House occlusion_area must be PropOcclusionArea2D")
	assert(house.occlusion_area.get_node_or_null("CollisionShape2D") != null, "House occlusion area must have CollisionShape2D")
	assert(is_equal_approx(house.sprite.modulate.a, 1.0), "House sprite must initially have alpha 1.0")

	# Character entry
	player.global_position = house.global_position + Vector2(0, -100)
	house.occlusion_area._on_body_entered(player)
	assert(house.occlusion_area.is_occluded == true, "House should be marked occluded upon player entry")
	await house.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(house.sprite.modulate.a, 0.45), "House sprite alpha should tween to 0.45 on character entry")
	print("  [PASS] Character entry fades house sprite to alpha 0.45")

	# Character exit
	house.occlusion_area._on_body_exited(player)
	assert(house.occlusion_area.is_occluded == false, "House should be unoccluded when character exits")
	await house.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(house.sprite.modulate.a, 1.0), "House sprite alpha should return to 1.0 on exit")
	print("  [PASS] Character exit smoothly returns house sprite to alpha 1.0")

	house.queue_free()

	# -------------------------------------------------------------------------
	# TEST 4: HouseNipa Scene Roof/Wall Occlusion & Opacity Tweening
	# -------------------------------------------------------------------------
	print("\n[TEST 4] HouseNipa Scene Occlusion")
	var nipa_scene: PackedScene = load("res://scenes/objects/house/house_nipa.tscn")
	assert(nipa_scene != null, "Failed to load house_nipa.tscn")

	var nipa: House = nipa_scene.instantiate()
	world.add_child(nipa)
	# Manual signal suite; real overlaps are covered by integration tests.
	nipa.occlusion_area.monitoring = false
	await process_frame

	assert(nipa.occlusion_area != null, "HouseNipa must have an occlusion_area reference")
	assert(nipa.occlusion_area is PropOcclusionArea2D, "HouseNipa occlusion_area must be PropOcclusionArea2D")
	assert(nipa.occlusion_area.get_node_or_null("CollisionShape2D") != null, "HouseNipa occlusion area must have CollisionShape2D")
	assert(is_equal_approx(nipa.sprite.modulate.a, 1.0), "HouseNipa sprite must initially have alpha 1.0")

	# Character entry
	player.global_position = nipa.global_position + Vector2(0, -100)
	nipa.occlusion_area._on_body_entered(player)
	assert(nipa.occlusion_area.is_occluded == true, "HouseNipa should be marked occluded upon player entry")
	await nipa.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(nipa.sprite.modulate.a, 0.45), "HouseNipa sprite alpha should tween to 0.45 on character entry")
	print("  [PASS] Character entry fades nipa sprite to alpha 0.45")

	# Character exit
	nipa.occlusion_area._on_body_exited(player)
	assert(nipa.occlusion_area.is_occluded == false, "HouseNipa should be unoccluded when character exits")
	await nipa.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(nipa.sprite.modulate.a, 1.0), "HouseNipa sprite alpha should return to 1.0 on exit")
	print("  [PASS] Character exit smoothly returns nipa sprite to alpha 1.0")

	nipa.queue_free()

	# -------------------------------------------------------------------------
	# TEST 5: Multi-Character Tracking
	# -------------------------------------------------------------------------
	print("\n[TEST 5] Multi-Character Tracking & Exit Behavior")
	var test_tree: TreeLarge = tree_scene.instantiate()
	world.add_child(test_tree)
	# Manual signal suite; real overlaps are covered by integration tests.
	test_tree.occlusion_area.monitoring = false

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	assert(playmate_scene != null, "Failed to load playmate.tscn")
	var playmate: Playmate = playmate_scene.instantiate()
	world.add_child(playmate)
	playmate.set_physics_process(false)
	playmate.get_node("PlaymateWanderController").set_physics_process(false)
	await process_frame

	# 1. Player enters -> fades to 0.45
	player.global_position = test_tree.global_position + Vector2(0, -100)
	test_tree.occlusion_area._on_body_entered(player)
	await test_tree.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(test_tree.sprite.modulate.a, 0.45), "First character entry should fade prop")

	# 2. Playmate enters -> stays at 0.45
	playmate.global_position = test_tree.global_position + Vector2(0, -100)
	test_tree.occlusion_area._on_body_entered(playmate)
	assert(test_tree.occlusion_area.get_occluded_characters().size() == 2, "Both characters should be tracked")
	assert(is_equal_approx(test_tree.sprite.modulate.a, 0.45), "Second character entry keeps prop faded")

	# 3. Player exits -> prop should still remain faded because Playmate is inside!
	test_tree.occlusion_area._on_body_exited(player)
	assert(test_tree.occlusion_area.is_occluded == true, "Prop must remain occluded while Playmate is still inside")
	assert(is_equal_approx(test_tree.sprite.modulate.a, 0.45), "Prop must not return to 1.0 while other characters remain")

	# 4. Playmate exits -> prop returns to 1.0 now that all characters exited
	test_tree.occlusion_area._on_body_exited(playmate)
	assert(test_tree.occlusion_area.is_occluded == false, "Prop should be unoccluded when all characters exit")
	await test_tree.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(test_tree.sprite.modulate.a, 1.0), "Prop smoothly returns to 1.0 when last character exits")
	print("  [PASS] Multi-character tracking preserves occlusion until all characters exit")

	test_tree.queue_free()
	playmate.queue_free()

	# -------------------------------------------------------------------------
	# TEST 6: Character Despawn / Tree Exited Resilience
	# -------------------------------------------------------------------------
	print("\n[TEST 6] Character Despawn Resilience")
	var despawn_tree: TreeLarge = tree_scene.instantiate()
	world.add_child(despawn_tree)
	# Manual signal suite; real overlaps are covered by integration tests.
	despawn_tree.occlusion_area.monitoring = false

	var temp_char := CharacterBody2D.new()
	world.add_child(temp_char)
	await process_frame

	temp_char.global_position = despawn_tree.global_position + Vector2(0, -100)
	despawn_tree.occlusion_area._on_body_entered(temp_char)
	await despawn_tree.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(despawn_tree.sprite.modulate.a, 0.45), "Temp character should trigger fade")

	# Remove character from tree unexpectedly (despawn / queue_free)
	world.remove_child(temp_char)
	temp_char.queue_free()
	await process_frame

	# Trigger clean check
	despawn_tree.occlusion_area._clean_invalid_characters()
	despawn_tree.occlusion_area._update_occlusion_state()
	if despawn_tree.occlusion_area.get_fade_tween() != null:
		await despawn_tree.occlusion_area.get_fade_tween().finished
	assert(is_equal_approx(despawn_tree.sprite.modulate.a, 1.0), "Despawned character should restore prop to full opacity")
	print("  [PASS] Despawned / freed character gracefully restores opacity to 1.0")

	despawn_tree.queue_free()

	# -------------------------------------------------------------------------
	# TEST 7: Non-Character Obstacle Rejection
	# -------------------------------------------------------------------------
	print("\n[TEST 7] Non-Character Body Rejection")
	var filter_tree: TreeLarge = tree_scene.instantiate()
	world.add_child(filter_tree)
	# Manual signal suite; real overlaps are covered by integration tests.
	filter_tree.occlusion_area.monitoring = false

	var static_obstacle := StaticBody2D.new()
	world.add_child(static_obstacle)
	await process_frame

	filter_tree.occlusion_area._on_body_entered(static_obstacle)
	assert(filter_tree.occlusion_area.is_occluded == false, "StaticBody2D must not trigger occlusion")
	assert(is_equal_approx(filter_tree.sprite.modulate.a, 1.0), "Tree sprite must stay 1.0 when static body enters")
	print("  [PASS] Non-character body does not trigger occlusion fade")

	filter_tree.queue_free()
	static_obstacle.queue_free()

	# -------------------------------------------------------------------------
	# TEST 8: All House Variants Corner & Roof Area Bounds Verification
	# -------------------------------------------------------------------------
	print("\n[TEST 8] All House Variants Corner Clearance & Roof Bounds")
	var house_paths := [
		"res://scenes/objects/house/house_bungalow.tscn",
		"res://scenes/objects/house/house_amakan.tscn",
		"res://scenes/objects/house/house_timber.tscn",
		"res://scenes/objects/house/house_nipa.tscn"
	]

	for h_path in house_paths:
		var scene: PackedScene = load(h_path)
		assert(scene != null, "Failed to load " + h_path)
		var test_house: House = scene.instantiate()
		world.add_child(test_house)
		test_house.global_position = Vector2(500, 500)

		# Wait for physics simulation
		for f in 15:
			await physics_frame

		# Verify left corner is NOT occluded
		player.global_position = test_house.global_position + Vector2(-140, 15)
		for f in 15:
			await physics_frame
		assert(test_house.occlusion_area.is_occluded == false, h_path.get_file() + " left corner must not trigger occlusion")
		assert(is_equal_approx(test_house.sprite.modulate.a, 1.0), h_path.get_file() + " left corner alpha must be 1.0")

		# Verify right corner is NOT occluded
		player.global_position = test_house.global_position + Vector2(130, 15)
		for f in 15:
			await physics_frame
		assert(test_house.occlusion_area.is_occluded == false, h_path.get_file() + " right corner must not trigger occlusion")
		assert(is_equal_approx(test_house.sprite.modulate.a, 1.0), h_path.get_file() + " right corner alpha must be 1.0")

		# Verify front door is NOT occluded
		player.global_position = test_house.get_front_door_position()
		for f in 15:
			await physics_frame
		assert(test_house.occlusion_area.is_occluded == false, h_path.get_file() + " door must not trigger occlusion")
		assert(is_equal_approx(test_house.sprite.modulate.a, 1.0), h_path.get_file() + " door alpha must be 1.0")

		# Verify behind roof DOES trigger occlusion
		player.global_position = test_house.global_position + Vector2(0, -100)
		for f in 20:
			await physics_frame
		assert(test_house.occlusion_area.is_occluded == true, h_path.get_file() + " behind roof must trigger occlusion")
		assert(is_equal_approx(test_house.sprite.modulate.a, 0.45), h_path.get_file() + " behind roof alpha must fade to 0.45")

		test_house.queue_free()
		for f in 5:
			await physics_frame

	print("  [PASS] All house variants clear corners and fade behind roof")

	player.queue_free()
	world.queue_free()

	print("\n=========================================================")
	print("ALL PROP OCCLUSION FADE TESTS PASSED SUCCESSFULLY!")
	print("=========================================================")
	quit(0)

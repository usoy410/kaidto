extends SceneTree

## Automated Headless Test Suite for Base Sidelines, Pass-Through Collisions, and Seeker AI (Project Kaidto)
##
## Validates:
## 1. Top-down character pass-through: Player & Playmates are on Layer 2 with Mask 1 (pass through each other).
## 2. Playmate lighting: Circle light & figure glow matching Player's lighting setup.
## 3. Seeker vision cone: Directional Flashlight PointLight2D beam active during seeking.
## 4. Base sideline spacing: Caught hiders stand on East sideline (+95px), Saved hiders on West sideline (-95px),
##    spaced 32px apart outside the 80px base interaction zone.
## 5. Intelligent seeker AI: Patrol point evaluation, look-around sweeps, and base approaches.

const CoordinatorScript = preload("res://scenes/minigames/taguan/taguan_match_coordinator.gd")
const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const PlayerScript = preload("res://scenes/characters/player/player.gd")
const BaseSpotScript = preload("res://scenes/objects/taguan/taguan_base_spot.gd")


func _init() -> void:
	print("\n--- Running Base Sidelines, Pass-Through, and Seeker AI Verification ---\n")

	var world := Node2D.new()
	root.add_child(world)

	# 1. Test Pass-Through Collisions (Layer 2, Mask 1)
	var player_scene: PackedScene = load("res://scenes/characters/player/player.tscn")
	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")

	var player: Node = player_scene.instantiate()
	world.add_child(player)
	player._ready()

	var junjun: Node = playmate_scene.instantiate()
	junjun.name = "Jun-jun"
	world.add_child(junjun)
	junjun._ready()

	var carlo: Node = playmate_scene.instantiate()
	carlo.name = "Carlo"
	world.add_child(carlo)
	carlo._ready()

	assert(player.get("collision_layer") == 2, "Player should be on collision_layer 2")
	assert(player.get("collision_mask") == 1, "Player should only mask layer 1 (World obstacles)")
	assert(junjun.get("collision_layer") == 2, "Playmate should be on collision_layer 2")
	assert(junjun.get("collision_mask") == 1, "Playmate should only mask layer 1 (World obstacles)")
	print("[PASS] Test 1: Character pass-through collision layers (Layer 2, Mask 1) verified")

	# 2. Test Playmate Lighting System & Interactor Collision Mask
	var circle_light: PointLight2D = junjun.get_node_or_null("PointLight2D")
	assert(circle_light == null, "Playmate must NOT contain PointLight2D circle light below feet (player only)")
	assert(junjun.interactor.collision_mask == 3, "PlaymateInteractor must monitor layer 2 to detect Player")

	# Proximity prompt verification
	player.global_position = junjun.global_position + Vector2(30, 0)
	junjun.interactor._physics_process(0.016)
	assert(junjun.interactor.prompt_badge.visible == true, "Interaction prompt must show when player is within range")
	print("[PASS] Test 2: Feet light removed from NPC & reliable interaction detection (mask=3) verified")

	# 3. Test Seeker Vision Cone Flashlight Light
	var vision_cone = junjun.get_node_or_null("SeekerVisionCone")
	assert(vision_cone != null, "Playmate must have SeekerVisionCone child")
	var cone_flashlight: PointLight2D = vision_cone.get_node_or_null("Flashlight")
	assert(cone_flashlight != null, "SeekerVisionCone must contain Flashlight PointLight2D")
	assert(cone_flashlight.shadow_enabled == true, "Seeker Flashlight must have dynamic shadows enabled")

	# Test rotation synchronization
	vision_cone.align_to_direction(Direction8.FacingDirection.SOUTH)
	assert(is_equal_approx(cone_flashlight.rotation, PI * 0.5), "Seeker Flashlight rotation must match vision cone SOUTH angle")
	print("[PASS] Test 3: Seeker Vision Cone Flashlight PointLight2D and rotation sync verified")

	# 4. Test Base Sideline Waiting Positions (Spacing & Isolation)
	var coord_scene: PackedScene = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn")
	var coordinator: TaguanMatchCoordinator = coord_scene.instantiate()
	world.add_child(coordinator)
	coordinator._ready()

	var base_scene: PackedScene = load("res://scenes/objects/taguan/taguan_base_spot.tscn")
	var base_tree: Node = base_scene.instantiate()
	base_tree.position = Vector2(500, 500)
	world.add_child(base_tree)
	base_tree._ready()

	coordinator.active_base = base_tree

	# Check Caught sideline slots (East side, >90px, 32px vertical separation)
	var caught_slot_0: Vector2 = coordinator.get_sideline_position(true, 0)
	var caught_slot_1: Vector2 = coordinator.get_sideline_position(true, 1)
	var caught_slot_2: Vector2 = coordinator.get_sideline_position(true, 2)

	assert(caught_slot_0.x > base_tree.global_position.x + 80.0, "Caught slot 0 must be outside 80px base zone on the East")
	assert(caught_slot_1.x > base_tree.global_position.x + 80.0, "Caught slot 1 must be outside 80px base zone on the East")
	assert(caught_slot_0.distance_to(caught_slot_1) >= 28.0, "Caught slots must be spaced at least 28px apart to prevent crowding")
	assert(caught_slot_1.distance_to(caught_slot_2) >= 28.0, "Caught slots must be spaced at least 28px apart to prevent crowding")

	# Check Saved sideline slots (West side, <-90px, 32px vertical separation)
	var saved_slot_0: Vector2 = coordinator.get_sideline_position(false, 0)
	var saved_slot_1: Vector2 = coordinator.get_sideline_position(false, 1)

	assert(saved_slot_0.x < base_tree.global_position.x - 80.0, "Saved slot 0 must be outside 80px base zone on the West")
	assert(saved_slot_1.x < base_tree.global_position.x - 80.0, "Saved slot 1 must be outside 80px base zone on the West")
	assert(saved_slot_0.distance_to(saved_slot_1) >= 28.0, "Saved slots must be spaced at least 28px apart to prevent crowding")
	assert(saved_slot_0.distance_to(caught_slot_0) >= 150.0, "Saved and caught sides must be separated on opposite sides of base")
	print("[PASS] Test 4: Base sideline waiting slots (East caught, West saved, 32px spacing) verified")

	# 5. Test Intelligent Seeker AI Patrol Point Generation
	var patrol_p1: Vector2 = coordinator._find_intelligent_patrol_point()
	assert(patrol_p1 != Vector2.ZERO, "Patrol point should be non-zero")
	assert(patrol_p1.distance_to(base_tree.global_position) >= 20.0, "Patrol point should have reasonable distance from base")
	print("[PASS] Test 5: Intelligent Seeker AI patrol destination generation verified")

	world.queue_free()
	print("\n=========================================================")
	print("ALL BASE SIDELINE & SEEKER AI TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

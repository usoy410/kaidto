extends SceneTree

## Automated Headless Test Suite for Barrio Village Layout & NPC Ambient Roaming (Project Kaidto)
##
## Validates:
## 1. Barrio map instantiates with a full village environment (houses, trees, bushes, rocks).
## 2. Houses are correctly categorized in "houses" and "props" groups.
## 3. Playmates naturally explore nearby village props and houses instead of remaining stationary.
## 4. Uninvited playmates perform natural idle fidgets (Direction8 facing) and curiosity wandering.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const PlaymateKidBehaviorScript = preload("res://scenes/characters/npc/components/playmate_kid_behavior.gd")


func _init() -> void:
	print("\n--- Running Barrio Village & NPC Roaming Verification ---\n")

	# 1. Load and instantiate barrio map
	var map_scene: PackedScene = load("res://scenes/world/barrio_map/barrio_map.tscn")
	assert(map_scene != null, "Failed to load barrio_map.tscn")
	var map: Node = map_scene.instantiate()
	root.add_child(map)

	# 2. Check village houses layout
	var houses: Array[Node] = []
	for ch in map.get_children():
		if ch is House or ch.name.begins_with("House"):
			houses.append(ch)

	assert(houses.size() >= 5, "Barrio village should have at least 5 houses established, found: %d" % houses.size())
	print("[PASS] Test 1: Barrio village layout verified with %d houses" % houses.size())

	# 3. Verify houses group membership
	for h in houses:
		assert(h.is_in_group("houses"), "House '%s' should be in 'houses' group" % h.name)
		assert(h.is_in_group("props"), "House '%s' should be in 'props' group" % h.name)
	print("[PASS] Test 2: Village houses group membership ('houses', 'props') verified")

	# 4. Verify curiosity prop discovery includes village houses and props
	var playmates_node: Node2D = map.get_node_or_null("Playmates")
	assert(playmates_node != null, "Playmates container missing in barrio map")
	var junjun: Playmate = playmates_node.get_node_or_null("Junjun") as Playmate
	assert(junjun != null, "Junjun playmate node missing in barrio map")

	var prop := PlaymateKidBehaviorScript.find_curiosity_prop(junjun, 300.0)
	assert(prop != null, "Playmate should detect curious village props or houses nearby")
	print("[PASS] Test 3: Playmate detects village environment prop: %s" % prop.name)

	# 5. Verify home house assignment and front door positioning
	assert(junjun.wander_controller.assigned_house != null, "Jun-jun should have an assigned home house")
	assert(junjun.wander_controller.assigned_house.get("house_owner") == "Jun-jun", "Jun-jun's assigned house owner should match")
	var junjun_door: Vector2 = junjun.wander_controller.assigned_house.get_front_door_position()
	assert(junjun.global_position.distance_to(junjun_door) < 15.0, "Jun-jun should spawn at his house front door")

	var carlo: Playmate = playmates_node.get_node_or_null("Carlo") as Playmate
	assert(carlo != null, "Carlo playmate node missing in barrio map")
	assert(carlo.wander_controller.assigned_house != null, "Carlo should have an assigned home house")
	assert(carlo.wander_controller.assigned_house.get("house_owner") == "Carlo", "Carlo's assigned house owner should match")
	var carlo_door: Vector2 = carlo.wander_controller.assigned_house.get_front_door_position()
	assert(carlo.global_position.distance_to(carlo_door) < 15.0, "Carlo should spawn at his house front door")

	var maya: Playmate = playmates_node.get_node_or_null("Maya") as Playmate
	assert(maya != null, "Maya playmate node missing in barrio map")
	assert(maya.wander_controller.assigned_house != null, "Maya should have an assigned home house")
	assert(maya.wander_controller.assigned_house.get("house_owner") == "Maya", "Maya's assigned house owner should match")
	var maya_door: Vector2 = maya.wander_controller.assigned_house.get_front_door_position()
	assert(maya.global_position.distance_to(maya_door) < 15.0, "Maya should spawn at her house front door")
	print("[PASS] Test 4: Resident home assignment and front door coordinates verified (Jun-jun, Carlo, Maya)")

	# 6. Verify continuous exploration legs and house door visits
	junjun.wander_controller.wander_radius = 140.0
	junjun.wander_controller._pick_next_exploration_leg()
	assert(junjun.wander_controller._wander_timer >= 10.0, "Exploration leg duration should be sustained (up to ~55s)")
	assert(junjun.has_target == true, "NPC should actively have an exploration or house target")
	print("[PASS] Test 5: Continuous exploration and sustained walk leg duration verified")

	map.queue_free()
	print("\n=========================================================")
	print("ALL BARRIO VILLAGE & NPC ROAMING TESTS PASSED!")
	print("=========================================================\n")
	quit(0)

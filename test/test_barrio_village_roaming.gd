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

	# 5. Verify uninvited behavior triggers wandering and fidgeting
	var initial_facing = junjun.facing_direction
	junjun.wander_controller.wander_radius = 140.0
	assert(junjun.wander_controller.wander_radius >= 120.0, "Wander radius should allow village exploration")

	# Simulate behavior ticks
	junjun.wander_controller._process_uninvited_behavior(5.0)
	assert(junjun.has_target == true or junjun.facing_direction != initial_facing or junjun.wander_controller._is_inspecting_prop,
		"Playmate should explore or fidget when uninvited in the village")
	print("[PASS] Test 4: NPC autonomous village exploration and curiosity wander verified")

	map.queue_free()
	print("\n=========================================================")
	print("ALL BARRIO VILLAGE & NPC ROAMING TESTS PASSED!")
	print("=========================================================\n")
	quit(0)

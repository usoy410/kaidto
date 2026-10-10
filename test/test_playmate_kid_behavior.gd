extends SceneTree

## Automated Headless Test Suite for Playmate Kid Behavior & Anti-Clustering (Project Kaidto)
##
## Validates:
## 1. Distinct archetype formation offsets (Jun-jun, Carlo, Maya).
## 2. Peer separation anti-clustering force (prevents playmates stacking/overlapping).
## 3. Curiosity prop detection (bushes, rocks, trees) and exploration wander triggers.
## 4. Idle look-around fidgets (Direction8 facing variation while standing).
## 5. Authentic 90s barrio kid dialogue banter generation.
## 6. Multi-companion companion travel without clustering.

const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")
const PlaymateKidBehaviorScript = preload("res://scenes/characters/npc/components/playmate_kid_behavior.gd")


func _init() -> void:
	print("\n--- Running Playmate Kid Behavior & Anti-Clustering Verification ---\n")

	var world := Node2D.new()
	root.add_child(world)

	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	assert(playmate_scene != null, "Failed to load playmate.tscn")

	# 1. Archetype Formation Offsets
	var junjun = playmate_scene.instantiate()
	world.add_child(junjun)
	junjun._ready()
	junjun.archetype = PlaymateScript.Archetype.JUN_JUN

	var carlo = playmate_scene.instantiate()
	world.add_child(carlo)
	carlo._ready()
	carlo.archetype = PlaymateScript.Archetype.CARLO

	var maya = playmate_scene.instantiate()
	world.add_child(maya)
	maya._ready()
	maya.archetype = PlaymateScript.Archetype.MAYA

	var player_facing := Vector2.RIGHT
	var offset_junjun := PlaymateKidBehaviorScript.get_archetype_offset(junjun, player_facing)
	var offset_carlo := PlaymateKidBehaviorScript.get_archetype_offset(carlo, player_facing)
	var offset_maya := PlaymateKidBehaviorScript.get_archetype_offset(maya, player_facing)

	assert(offset_junjun != offset_carlo, "Jun-jun and Carlo must have distinct formation offsets")
	assert(offset_junjun != offset_maya, "Jun-jun and Maya must have distinct formation offsets")
	assert(offset_carlo != offset_maya, "Carlo and Maya must have distinct formation offsets")
	print("[PASS] Test 1: Archetype formation offsets produce distinct, non-overlapping companion slots")

	# 2. Peer Separation (Anti-Clustering)
	# Place Jun-jun and Carlo right on top of each other
	junjun.position = Vector2(100.0, 100.0)
	junjun.global_position = junjun.position
	carlo.position = Vector2(105.0, 100.0) # 5px apart (severely clustered)
	carlo.global_position = carlo.position

	var separation := PlaymateKidBehaviorScript.get_peer_separation(junjun, [carlo], 40.0)
	assert(separation.length() > 0.0, "Separation vector should be non-zero when clustered")
	assert(separation.x < 0.0, "Jun-jun should be pushed away from Carlo to the left (negative x)")
	print("[PASS] Test 2: Peer separation force pushes overlapping playmates apart")

	# 3. Environmental Curiosity Prop Detection
	var bush_scene: PackedScene = load("res://scenes/objects/bushes/hiding_bush.tscn")
	var bush = bush_scene.instantiate()
	bush.position = Vector2(150.0, 100.0) # 50px away from Jun-jun
	bush.global_position = bush.position
	world.add_child(bush)

	var detected_prop := PlaymateKidBehaviorScript.find_curiosity_prop(junjun, 100.0)
	assert(detected_prop != null, "Curiosity prop detection should discover nearby bush")
	assert(detected_prop == bush, "Discovered prop should be the nearby bush")
	print("[PASS] Test 3: Curiosity prop detection finds nearby barrio objects for exploration")

	# 4. Ambient Wander & Curiosity Trigger
	var player_pos := Vector2(200.0, 200.0)
	var wandered_to_prop := PlaymateKidBehaviorScript.trigger_curiosity_wander(junjun, player_pos, [carlo, maya])
	assert(junjun.has_target == true, "trigger_curiosity_wander should assign a walk target")
	print("[PASS] Test 4: Curiosity wander successfully commands autonomous destination")

	# 5. Idle Look-Around Fidgets
	var initial_facing := Direction8.FacingDirection.SOUTH
	var new_facing := PlaymateKidBehaviorScript.get_random_facing(initial_facing)
	assert(new_facing != initial_facing, "Random look-around should pick a different Direction8 angle")
	print("[PASS] Test 5: Idle fidgeting alternates facing direction naturally")

	# 6. Authentic 90s Filipino Childhood Dialogue
	var junjun_banter := PlaymateKidBehaviorScript.get_ambient_banter("Jun-jun")
	var carlo_banter := PlaymateKidBehaviorScript.get_ambient_banter("Carlo")
	var maya_banter := PlaymateKidBehaviorScript.get_ambient_banter("Maya")
	var catchup_banter := PlaymateKidBehaviorScript.get_catchup_banter("Jun-jun")
	var inspect_banter := PlaymateKidBehaviorScript.get_inspection_banter("Maya")

	assert(junjun_banter.length() > 0, "Jun-jun banter should not be empty")
	assert(carlo_banter.length() > 0, "Carlo banter should not be empty")
	assert(maya_banter.length() > 0, "Maya banter should not be empty")
	assert(catchup_banter.contains("hintay") or catchup_banter.contains("Hintay"), "Catchup shout should ask to wait")
	assert(inspect_banter.length() > 0, "Inspection banter should not be empty")
	print("[PASS] Test 6: Authentic barrio dialogue lines generated for all archetypes")

	# 7. Integrated Multi-Companion Travel Dispersion
	junjun.is_invited = true
	carlo.is_invited = true
	maya.is_invited = true

	# Simulate player moving far ahead
	var player_target := Vector2(350.0, 300.0)
	junjun.wander_controller.follow_trigger_distance = 60.0
	carlo.wander_controller.follow_trigger_distance = 60.0

	# Process follow step
	junjun.wander_controller._process_invited_behavior(0.016)
	carlo.wander_controller._process_invited_behavior(0.016)

	assert(junjun.target_position != carlo.target_position, "Playmates must target distinct formation positions to avoid clustering")
	print("[PASS] Test 7: Multi-companion travel assigns distinct destinations to avoid clustering")

	world.queue_free()
	print("\n=========================================================")
	print("ALL PLAYMATE KID BEHAVIOR TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

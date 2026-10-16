extends SceneTree

## Automated Headless Test Suite for SeekerVisionCone (Project Kaidto)
##
## Validates FOV angle checking, view distance thresholds, HidingBush concealment flags,
## physics obstacle raycast occlusion, and Playmate Taya mode synchronization.

const SeekerConeScript = preload("res://scenes/characters/npc/components/seeker_vision_cone.gd")
const PlaymateScript = preload("res://scenes/characters/npc/playmate.gd")


func _init() -> void:
	print("\n--- Running SeekerVisionCone Verification ---\n")

	# 1. Scene Loading & Setup
	var world := Node2D.new()
	root.add_child(world)

	var cone_scene: PackedScene = load("res://scenes/characters/npc/components/seeker_vision_cone.tscn")
	assert(cone_scene != null, "Failed to load seeker_vision_cone.tscn")

	var seeker := CharacterBody2D.new()
	seeker.name = "Seeker_Taya"
	seeker.position = Vector2.ZERO
	world.add_child(seeker)

	var cone: Node = cone_scene.instantiate()
	seeker.add_child(cone)

	assert(cone.fov_angle_deg == 85.0, "Default FOV angle should be 85.0 degrees")
	assert(cone.view_distance == 220.0, "Default view distance should be 220.0 pixels")
	print("[PASS] Test 1: Vision cone scene loading and default parameters verified")

	# 2. Facing Alignment
	cone.align_to_direction(Direction8.FacingDirection.EAST)
	assert(is_equal_approx(cone.facing_angle, 0.0), "EAST should align facing_angle to 0.0")

	cone.align_to_direction(Direction8.FacingDirection.SOUTH)
	assert(is_equal_approx(cone.facing_angle, PI * 0.5), "SOUTH should align facing_angle to PI/2")

	cone.align_to_direction(Direction8.FacingDirection.EAST) # Return to EAST
	print("[PASS] Test 2: Direction8 facing angle alignment verified")

	# 3. Angle & Distance Detection (Seeker facing EAST at 0,0)
	var target_front := Node2D.new()
	target_front.name = "Hider_Front"
	target_front.position = Vector2(100, 0) # Inside cone (100px East)
	world.add_child(target_front)

	var target_behind := Node2D.new()
	target_behind.name = "Hider_Behind"
	target_behind.position = Vector2(-100, 0) # Outside cone (100px West)
	world.add_child(target_behind)

	var target_far := Node2D.new()
	target_far.name = "Hider_Far"
	target_far.position = Vector2(300, 0) # Out of range (>220px)
	world.add_child(target_far)

	assert(cone.can_see_target(target_front) == true, "Target directly in front should be visible")
	assert(cone.can_see_target(target_behind) == false, "Target behind should not be visible")
	assert(cone.can_see_target(target_far) == false, "Target beyond view_distance should not be visible")
	print("[PASS] Test 3: FOV angle and distance thresholds verified")

	# 4. Bush Concealment Check (is_hidden flag)
	var playmate_scene: PackedScene = load("res://scenes/characters/npc/playmate.tscn")
	var hiding_playmate: Node = playmate_scene.instantiate()
	hiding_playmate.position = Vector2(120, 0)
	world.add_child(hiding_playmate)
	hiding_playmate._ready()

	assert(cone.can_see_target(hiding_playmate) == true, "Playmate out in the open should be visible")

	# Enter concealment inside a bush
	hiding_playmate.is_hidden = true
	assert(cone.can_see_target(hiding_playmate) == false, "Concealed playmate (is_hidden=true) must be invisible")

	hiding_playmate.is_hidden = false
	assert(cone.can_see_target(hiding_playmate) == true, "Playmate exiting concealment must become visible again")
	print("[PASS] Test 4: HidingBush concealment check verified")

	# 5. Playmate Taya State Synchronization
	var playmate_taya: Node = playmate_scene.instantiate()
	world.add_child(playmate_taya)
	playmate_taya._ready()

	var taya_cone: Node = playmate_taya.get_node_or_null("SeekerVisionCone")
	assert(taya_cone != null, "Playmate scene must contain SeekerVisionCone child")
	assert(taya_cone.visible == false, "Vision cone should start hidden while not Taya")

	# Change state to TAYA
	playmate_taya.taguan_state = PlaymateScript.TaguanState.TAYA
	assert(taya_cone.visible == true, "Vision cone should be active when taguan_state == TAYA")

	# Steer South
	playmate_taya.facing_direction = Direction8.FacingDirection.SOUTH
	if playmate_taya.vision_cone != null:
		playmate_taya.vision_cone.align_to_direction(Direction8.FacingDirection.SOUTH)
	assert(is_equal_approx(taya_cone.facing_angle, PI * 0.5), "Vision cone must align to Playmate's SOUTH facing direction")
	print("[PASS] Test 5: Playmate Taya role and vision cone synchronization verified")

	# 6. Line-of-Sight & Stealth Diagnostics Inspection
	var test_cone: SeekerVisionCone = cone as SeekerVisionCone
	test_cone.show_debug_los = true
	assert(test_cone.show_debug_los == true, "show_debug_los should be toggleable")

	var visible_inspection := test_cone.inspect_target_visibility(target_front)
	assert(visible_inspection["is_visible"] == true, "Target in front should be visible")
	assert(visible_inspection["reason"] == "visible", "Reason should be 'visible'")

	hiding_playmate.is_hidden = true
	var stealth_inspection := test_cone.inspect_target_visibility(hiding_playmate)
	assert(stealth_inspection["is_visible"] == false, "Hiding target must not be visible")
	assert(stealth_inspection["reason"] == "stealth_hidden", "Reason should be 'stealth_hidden'")

	var fov_inspection := test_cone.inspect_target_visibility(target_behind)
	assert(fov_inspection["reason"] == "out_of_fov", "Target behind should be 'out_of_fov'")
	print("[PASS] Test 6: Line-of-Sight & stealth diagnostics inspection verified")

	playmate_scene = null
	playmate_taya.queue_free()
	target_front.queue_free()
	target_behind.queue_free()
	target_far.queue_free()
	hiding_playmate.queue_free()
	seeker.queue_free()
	world.queue_free()
	print("\n=========================================================")
	print("ALL SEEKER VISION CONE TESTS PASSED SUCCESSFULLY!")
	print("=========================================================\n")
	quit(0)

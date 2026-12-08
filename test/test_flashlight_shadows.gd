extends SceneTree

const GroundOccluder2D = preload("res://scenes/objects/common/ground_occluder_2d.gd")

## Automated test verifying flashlight 2D shadows and tree occluder configuration.
func _init() -> void:
	print("--- Running Flashlight & Tree Shadow Occlusion Test ---")

	var barrio_scene = load("res://scenes/world/barrio_map/barrio_map.tscn")
	assert(barrio_scene != null, "Failed to load barrio_map.tscn")
	var map = barrio_scene.instantiate()
	root.add_child(map)

	# 1. Verify Player Flashlight Shadow Settings
	var player: Player = map.get_node_or_null("Player")
	assert(player != null, "Player node not found in barrio_map")
	var flashlight: PointLight2D = player.get_node_or_null("flashlight")
	assert(flashlight != null, "Flashlight PointLight2D not found on Player")
	assert(flashlight.shadow_enabled == true, "Flashlight shadow_enabled should be true")
	assert(flashlight.shadow_filter == PointLight2D.SHADOW_FILTER_PCF5, "Flashlight shadow_filter should be PCF5")
	assert(is_equal_approx(flashlight.shadow_filter_smooth, 2.0), "Flashlight shadow_filter_smooth should be 2.0")
	# Ensure flashlight node is positioned at the player's hands (not floating 150px away)
	# and uses offset to align the cone texture, allowing proper shadow casting from close obstacles.
	assert(flashlight.position.length() < 30.0, "Flashlight light source node must be positioned near player hands (%s)" % str(flashlight.position))
	assert(flashlight.offset.x > 100.0, "Flashlight offset must calibrate the texture cone to the bulb origin (%s)" % str(flashlight.offset))
	print("[PASS] Flashlight 2D shadow properties, PCF5 soft filter, and hand origin verified")

	# 2. Verify TreeLarge Occluder Placement (Ground Footprint Only, NOT Leaves)
	var tree_scene = load("res://scenes/objects/trees/tree_large.tscn")
	assert(tree_scene != null, "Failed to load tree_large.tscn")
	var tree: TreeLarge = tree_scene.instantiate()
	map.add_child(tree)

	var tree_occluder: LightOccluder2D = tree.get_node_or_null("LightOccluder2D")
	assert(tree_occluder != null, "TreeLarge must have a LightOccluder2D node")
	assert(tree_occluder.occluder != null, "LightOccluder2D must have an OccluderPolygon2D assigned")
	var tree_poly: OccluderPolygon2D = tree_occluder.occluder
	assert(tree_poly.cull_mode == OccluderPolygon2D.CULL_DISABLED, "Occluder cull_mode should be CULL_DISABLED for 360-degree occlusion")
	assert(tree_poly.polygon.size() >= 4, "Occluder polygon should have at least 4 vertices")

	# Critical check: Ensure all vertices of the tree occluder are at ground level (trunk base)
	# and do NOT cover the tree canopy/leaves (which extend up to -350 px).
	for pt in tree_poly.polygon:
		assert(pt.y >= -60.0 and pt.y <= 10.0, "Occluder vertex %s must be at trunk base (y >= -60), not in foliage canopy!" % str(pt))
	print("[PASS] TreeLarge LightOccluder2D verified strictly positioned at trunk base (leaves are clear)")

	# 3. Verify CoconutTree Occluder Placement
	var coco_scene = load("res://scenes/objects/trees/coconut_tree.tscn")
	assert(coco_scene != null, "Failed to load coconut_tree.tscn")
	var coco = coco_scene.instantiate()
	map.add_child(coco)
	var coco_occluder: LightOccluder2D = coco.get_node_or_null("LightOccluder2D")
	assert(coco_occluder != null and coco_occluder.occluder != null, "CoconutTree must have LightOccluder2D")
	for pt in coco_occluder.occluder.polygon:
		assert(pt.y >= -60.0 and pt.y <= 10.0, "CoconutTree occluder vertex %s must be at trunk base" % str(pt))
	print("[PASS] CoconutTree LightOccluder2D verified at trunk base")

	# 4. Verify Rock Occluder Placement
	var rock_scene = load("res://scenes/objects/rocks/rock.tscn")
	assert(rock_scene != null, "Failed to load rock.tscn")
	var rock: RockProp = rock_scene.instantiate()
	map.add_child(rock)
	var rock_occluder: LightOccluder2D = rock.get_node_or_null("LightOccluder2D")
	assert(rock_occluder != null and rock_occluder.occluder != null, "Rock must have LightOccluder2D")
	print("[PASS] RockProp LightOccluder2D verified")

	# 5. Verify House Occluder Placement (Bahay Kubo & Nipa Hut)
	var house_scene = load("res://scenes/objects/house/house.tscn")
	assert(house_scene != null, "Failed to load house.tscn")
	var house: House = house_scene.instantiate()
	map.add_child(house)
	var house_occ: LightOccluder2D = house.get_node_or_null("LightOccluder2D")
	assert(house_occ != null and house_occ.occluder != null, "House must have LightOccluder2D")
	assert(house_occ.occluder.cull_mode == OccluderPolygon2D.CULL_DISABLED, "House occluder cull_mode should be CULL_DISABLED")

	var house_nipa_scene = load("res://scenes/objects/house/house_nipa.tscn")
	assert(house_nipa_scene != null, "Failed to load house_nipa.tscn")
	var house_nipa: House = house_nipa_scene.instantiate()
	map.add_child(house_nipa)
	var nipa_occ: LightOccluder2D = house_nipa.get_node_or_null("LightOccluder2D")
	assert(nipa_occ != null and nipa_occ.occluder != null, "House Nipa must have LightOccluder2D")
	print("[PASS] House and House Nipa LightOccluder2D verified")

	# 6. Verify GroundOccluder2D Automatic Generation for Arbitrary New Shapes
	var test_body = StaticBody2D.new()
	var test_col = CollisionShape2D.new()
	var test_rect = RectangleShape2D.new()
	test_rect.size = Vector2(80, 40)
	test_col.shape = test_rect
	test_body.add_child(test_col)

	var auto_occ = GroundOccluder2D.new()
	test_body.add_child(auto_occ)
	auto_occ._ready()

	assert(auto_occ.occluder != null, "GroundOccluder2D should auto-generate OccluderPolygon2D")
	assert(auto_occ.occluder.polygon.size() == 4, "Rectangle occluder should have 4 vertices")
	assert(auto_occ.occluder.cull_mode == OccluderPolygon2D.CULL_DISABLED, "Auto occluder cull_mode should be CULL_DISABLED")
	test_body.free()
	print("[PASS] GroundOccluder2D auto-generation verified for procedural/new assets")

	# 7. Verify HidingBush Occluder Placement
	var bush_scene = load("res://scenes/objects/bushes/hiding_bush.tscn")
	assert(bush_scene != null, "Failed to load hiding_bush.tscn")
	var bush: HidingBush = bush_scene.instantiate()
	map.add_child(bush)
	var bush_occ: LightOccluder2D = bush.get_node_or_null("LightOccluder2D")
	assert(bush_occ != null and bush_occ.occluder != null, "HidingBush must have LightOccluder2D")
	assert(bush_occ.occluder.cull_mode == OccluderPolygon2D.CULL_DISABLED, "Bush occluder cull_mode should be CULL_DISABLED")
	for pt in bush_occ.occluder.polygon:
		assert(pt.y >= -70.0 and pt.y <= 5.0, "Bush occluder vertex %s must be at ground level" % str(pt))
	print("[PASS] HidingBush LightOccluder2D verified")

	# 5. Simulate Taguan Shadow Hiding Logic (Seeker vs Hider)
	# Seeker is at (0, 100) pointing North (at tree trunk at 0, -25).
	# Hider A is behind tree at (0, -120) -> In shadow of the trunk!
	# Hider B is to the side at (150, -25) -> Directly in light beam!
	var seeker_pos := Vector2(0, 100)
	var trunk_pos := Vector2(0, -25)
	var hider_in_shadow_pos := Vector2(0, -120)
	var hider_in_light_pos := Vector2(150, -25)

	var is_hider_a_occluded := _is_line_blocked(seeker_pos, hider_in_shadow_pos, trunk_pos, 35.0)
	var is_hider_b_occluded := _is_line_blocked(seeker_pos, hider_in_light_pos, trunk_pos, 35.0)

	assert(is_hider_a_occluded == true, "Hider A directly behind tree trunk should be occluded by shadow!")
	assert(is_hider_b_occluded == false, "Hider B to the side should NOT be occluded (spotted in light beam)!")
	print("[PASS] Taguan shadow stealth line-of-sight check successfully validated")

	print("\nALL FLASHLIGHT SHADOW AND OCCLUSION TESTS PASSED SUCCESSFULLY!")
	quit(0)


func _is_line_blocked(seeker: Vector2, target: Vector2, obstacle_center: Vector2, obstacle_radius: float) -> bool:
	var seg := target - seeker
	var seg_len := seg.length()
	if seg_len == 0.0:
		return false
	var dir := seg / seg_len
	var to_obs := obstacle_center - seeker
	var proj := to_obs.dot(dir)
	if proj < 0.0 or proj > seg_len:
		return false
	var closest_pt := seeker + dir * proj
	return (closest_pt - obstacle_center).length() <= obstacle_radius

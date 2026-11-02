extends SceneTree

func _init(): call_deferred("run")

func freeze(node):
	node.set_physics_process(false)
	for child in node.get_children(): freeze(child)

func settle():
	await physics_frame
	await physics_frame

func run():
	var world = Node2D.new()
	root.add_child(world)
	current_scene = world
	var player = load("res://scenes/characters/player/player.tscn").instantiate()
	var npc = load("res://scenes/characters/npc/playmate.tscn").instantiate()
	var target = load("res://scenes/characters/npc/playmate.tscn").instantiate()
	var coord: TaguanMatchCoordinator = load("res://scenes/minigames/taguan/taguan_match_coordinator.tscn").instantiate()
	var base = Area2D.new()
	base.position = Vector2(-500, -500)
	for node in [player, npc, target, coord, base]: world.add_child(node)
	freeze(world)
	var wall = StaticBody2D.new()
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = Vector2(8, 100)
	collision.shape = shape
	wall.add_child(collision)
	world.add_child(wall)
	for seeker in [player, npc]:
		coord.start_match(base, seeker, [seeker, target])
		coord.phase = coord.MatchPhase.SEEKING
		seeker.position = Vector2(-18, 0)
		target.position = Vector2(18, 0)
		if seeker == npc: npc.vision_cone.align_to_vector(target.global_position - npc.vision_cone.global_position)
		await settle()
		coord.tag_hider_directly(target)
		assert(coord.caught_hiders.is_empty(), "Neither seeker can catch through a wall")
		coord._on_taya_spotted_target(target)
		assert(coord.spotted_hiders.is_empty(), "Panic cannot announce a target through cover")
		wall.position.y = 300
		await settle()
		target.position = Vector2(100, 0)
		coord.tag_hider_directly(target)
		assert(coord.caught_hiders.is_empty(), "An interaction cannot tag at a distance")
		target.position = Vector2(18, 0)
		if seeker == player: assert(coord.identification.submit(target,target))
		coord._process_seeking_phase(0.1)
		assert(coord.phase == coord.MatchPhase.ROUND_OVER)
		assert(not coord.seeker_ai.seeker_is_scanning, "Final tag must not restart patrol after results")
		assert(coord.caught_hiders == [target], "Clear contact catches for both seekers")
		assert(coord.series.first_caught == target)
		coord.cancel_match()
		wall.position = Vector2.ZERO
	wall.free()
	# Bush concealment persists outside; searching the same bush permits contact.
	# Keep the wider player capsule outside while remaining within the 40px tag radius.
	var bush = load("res://scenes/objects/bushes/hiding_bush.tscn").instantiate()
	bush.position = Vector2(160, 34)
	world.add_child(bush)
	for seeker in [player, npc]:
		coord.start_match(base, seeker, [seeker, target])
		coord.phase = coord.MatchPhase.SEEKING
		target.position = Vector2(232, 0)
		seeker.position = Vector2(266, 0)
		await settle()
		assert(target.is_hidden)
		assert(not StealthRules.shares_bush(seeker, target))
		assert(not StealthRules.clear_contact(seeker, target), "Nearby but outside bush is not a search")
		seeker.position = Vector2(215, 0)
		if seeker == npc: npc.vision_cone.align_to_vector(target.global_position - npc.vision_cone.global_position)
		await settle()
		assert(StealthRules.shares_bush(seeker, target))
		assert(StealthRules.clear_contact(seeker, target), "Searching a bush can find its occupant")
		if seeker == npc: assert(npc.vision_cone.can_see_target(target), "NPC bush searches follow shared occupancy")
		if seeker == player: assert(coord.identification.submit(target,target))
		coord.tag_hider_directly(target)
		assert(coord.caught_hiders == [target])
		coord.cancel_match()
	world.free()
	print("ALL FAIR CONTACT TESTS PASSED")
	quit()

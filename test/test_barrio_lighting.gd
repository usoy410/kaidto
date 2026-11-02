extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func run():
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	var clock := DayNightCycle.new()
	clock.name = "DayNightCycle"
	world.add_child(clock)
	clock.is_paused = true
	clock.set_time(20.0)
	var light := BarrioLight.new()
	world.add_child(light)
	light.update_light(1.0, 0.0)
	await physics_frame
	check(is_equal_approx(light.exposure_at(Vector2.ZERO), 1.0), "Lamp center fully exposed")
	check(is_zero_approx(light.exposure_at(Vector2(190, 0))), "Outside pool dark")
	check(is_equal_approx(light.exposure_at(Vector2(90, 0)), 0.5), "Linear radial falloff")
	var prior := light.exposure_at(Vector2(40, 0))
	light.update_light(1.0, 400.0)
	check(is_equal_approx(prior, light.exposure_at(Vector2(40, 0))), "Flicker never changes stealth")
	var wall := StaticBody2D.new()
	wall.position = Vector2(40, 0)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8, 100)
	collider.shape = shape
	wall.add_child(collider)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	check(is_zero_approx(light.exposure_at(Vector2(90, 0))), "Walls obstruct light exposure")
	light.update_light(0.0, 0.0)
	check(is_zero_approx(light.exposure_at(Vector2.ZERO)), "Off lamp gives no exposure")
	world.free()
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await physics_frame
	var lighting: BarrioLighting = map.get_node("BarrioLighting")
	map.get_node("DayNightCycle").is_paused = true
	map.get_node("DayNightCycle").set_time(20.0)
	await process_frame
	check(lighting.lights.size() == 14, "Nine openings, four lane posts, one lantern")
	var lane_post_colliders := 0
	for lamp in lighting.lights:
		if lamp.fixture_texture != null and lamp.fixture_texture.resource_path.contains("lane_pole"):
			check(lamp.collider_body != null, "Lane post must have collider body")
			check(lamp.collider_body.collision_layer == 1, "Lane post collider must be on world layer 1")
			var ray := PhysicsRayQueryParameters2D.create(lamp.global_position + Vector2(-30, 0), lamp.global_position, 1)
			var hit: Dictionary = map.get_world_2d().direct_space_state.intersect_ray(ray)
			check(not hit.is_empty() and hit.collider == lamp.collider_body, "Lane post blocks world raycasts")
			lane_post_colliders += 1
	check(lane_post_colliders == 4, "All four lane posts have collision")
	lighting.reduced_effects = true
	lighting._update_shadow_budget()
	var shadow_count := 0
	for node in map.find_children("*", "PointLight2D", true, false):
		if node.enabled and node.shadow_enabled: shadow_count += 1
	check(shadow_count <= 2, "Reduced effects cap two shadow lights")
	map.get_node("DayNightCycle").ambient_color_override = Color.BLACK
	await process_frame
	for lamp in lighting.lights: check(not lamp.lamp.visible, "Counting hides fixed light pools")
	map.get_node("DayNightCycle").set_time(13.0)
	check(is_equal_approx(BarrioLighting.range_factor(map.get_node("Player")), 1.0), "Daytime ranges unchanged")
	map.free()
	print("BARRIO LIGHTING: ", failures, " failures")
	quit(1 if failures else 0)

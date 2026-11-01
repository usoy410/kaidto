extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(value: bool, message: String):
	if not value:
		failures += 1
		push_error(message)
func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await physics_frame
	await physics_frame
	var service: BarrioLighting = map.get_node("BarrioLighting")
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	clock.set_time(20.0)
	await process_frame
	await process_frame
	check(service.openings.size() == 9, "Five interior doorways and four open windows")
	for opening in service.openings:
		check(opening.overlay.visible, "Opening glows at night")
		check(opening.overlay.get_parent() == opening.get_parent().sprite, "Opening follows house sprite transform and fade")
		var spill := opening.spill
		var ahead := spill.global_position + spill.spill_direction * 55.0
		var behind := spill.global_position - spill.spill_direction * 55.0
		check(spill.exposure_at(ahead) > 0.0, str(opening.get_parent().name) + str(opening.name) + " light exits facade unobstructed")
		check(is_zero_approx(spill.exposure_at(behind)), "No light through solid back wall")
	var post_count := 0
	for light in service.lights:
		if light.fixture_texture == null: continue
		check(light.glow.visible and light.core.visible, "Powered bulb visibly glows")
		check(light.core.material.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "Bulb remains bright under night modulation")
		if light.fixture_texture.resource_path.contains("lane_pole"):
			post_count += 1
			for i in VillagePaths.LOOP.size() - 1:
				var closest := Geometry2D.get_closest_point_to_segment(light.position, VillagePaths.LOOP[i], VillagePaths.LOOP[i + 1])
				check(closest.distance_to(light.position) >= 58.0, "Lamp posts outside clear main route")
	check(post_count == 4, "Four path edge lamp posts")
	clock.ambient_color_override = Color.BLACK
	await process_frame
	await process_frame
	for opening in service.openings: check(not opening.overlay.visible, "Counting suppresses interior glow")
	for light in service.lights:
		if light.glow != null: check(not light.glow.visible and not light.core.visible, "Counting suppresses bulb glow")
	clock.ambient_color_override = Color.TRANSPARENT
	clock.set_time(13.0)
	await process_frame
	await process_frame
	for opening in service.openings: check(not opening.overlay.visible, "Daytime restores original art")
	for light in service.lights:
		if light.glow != null: check(not light.glow.visible, "Bulbs off by day")
	map.free()
	await process_frame
	print("HOUSE LIGHT OPENINGS: ", failures, " failures")
	quit(1 if failures else 0)

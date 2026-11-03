extends SceneTree

## Repeatable CPU microbenchmark; not a device FPS or GPU performance claim.
func _init(): call_deferred("run")
func sample(label: String, work: Callable):
	var times: Array[int] = []
	for i in 100: work.call()
	for i in 500:
		var start := Time.get_ticks_usec()
		work.call()
		times.append(Time.get_ticks_usec() - start)
	times.sort()
	print(label, " median_us=", times[250], " p95_us=", times[475])
func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	await process_frame
	var lighting: BarrioLighting = map.get_node("BarrioLighting")
	var player: Player = map.get_node("Player")
	print("Godot=", Engine.get_version_info().string, " nodes=", map.find_children("*", "", true, false).size(), " fixed_lights=", lighting.lights.size())
	for hour in [6.1, 12.0, 20.0]:
		lighting.clock.set_time(hour)
		sample("lighting_hour_%s" % hour, func(): lighting._process(1.0 / 60.0))
	sample("uncached_budget_api", func(): BarrioLightBudget.apply(map, lighting.lights, player, false))
	sample("shadow_budget", lighting._update_shadow_budget)
	player.set_flashlight_on(true)
	sample("held_prop", func(): player.get_node("HeldFlashlight").sync_pose())
	map.free()
	quit()

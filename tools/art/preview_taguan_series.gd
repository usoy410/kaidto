extends SceneTree

## Capture setup, next-seeker results and final results using the native UI.
func _init(): call_deferred("capture")

func shot(path):
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func capture():
	if DisplayServer.get_name() == "headless":
		quit(2)
		return
	root.size = Vector2i(1080, 720)
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	map.get_node("DayNightCycle").is_paused = true
	var coord = map.get_node("TaguanMatchCoordinator")
	coord.set_physics_process(false)
	var player = map.get_node("Player")
	var kids = map.get_node("Playmates").get_children()
	var participants: Array[Node2D] = [player]
	for kid in kids:
		participants.append(kid)
		kid.set_physics_process(false)
		kid.wander_controller.set_physics_process(false)
	coord.active_base = map.get_node("Props/TaguanBaseSpot1")
	player.global_position = coord.active_base.global_position + Vector2(0, 80)
	coord._set_menu_lock(true)
	coord.series_panel.show_setup()
	await shot("res://docs/art/crayon/taguan_series_setup.png")
	coord.series.begin(participants, 5)
	coord.series.record_catch(kids[1])
	coord.series.finish(player, 2, 2)
	coord.series_panel.show_results(coord.series)
	await shot("res://docs/art/crayon/taguan_series_round.png")
	for i in range(4):
		coord.series.advance()
		coord.series.record_catch(kids[i])
		coord.series.finish(kids[i], 2, 2)
	coord.series_panel.show_results(coord.series)
	await shot("res://docs/art/crayon/taguan_series_final.png")
	quit()

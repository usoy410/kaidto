extends SceneTree
var failures := 0
func _init(): call_deferred("run")
func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)
func run():
	var map = load("res://scenes/world/barrio_map/barrio_map.tscn").instantiate()
	root.add_child(map)
	current_scene = map
	await process_frame
	var clock: DayNightCycle = map.get_node("DayNightCycle")
	clock.is_paused = true
	var music: BarrioMusic = map.get_node("BarrioAmbience/Music")
	music.set_process(false)
	check(music.day_player.playing and music.night_player.playing, "Both loop players run")
	for player in [music.day_player, music.night_player]:
		check(player.stream is AudioStreamMP3 and player.stream.loop, "User MP3 loops")
		check(player.stream.get_length() > 60.0, "Complete track imported")
	clock.set_time(13.0)
	music._process(5.0)
	check(music.night_mix == 0.0 and music.night_player.volume_linear == 0.0, "Daytime has only day music")
	clock.set_time(18.0)
	music._process(2.5)
	check(is_equal_approx(music.night_mix,0.5), "Dusk crossfade midpoint")
	check(is_equal_approx(music.day_player.volume_linear,music.night_player.volume_linear), "Both tracks audible halfway")
	clock.set_time(13.0)
	music._process(1.0)
	check(is_equal_approx(music.night_mix,0.3), "Rapid clock reversal continues without a volume jump")
	for hour in [18.0,21.0,0.0,5.99]:
		clock.set_time(hour)
		music._process(5.0)
		check(music.night_mix == 1.0 and music.day_player.volume_linear == 0.0, "Night music at " + str(hour))
	clock.set_time(6.0)
	music._process(5.0)
	check(music.night_mix == 0.0, "Dawn returns to day music")
	music.music_volume_db = -30.0
	music._process(0.0)
	check(is_equal_approx(music.day_player.volume_db,-30.0), "Music level is adjustable independently")
	music.day_player.seek(music.day_player.stream.get_length()-0.05)
	music.night_player.seek(music.night_player.stream.get_length()-0.05)
	await create_timer(0.3).timeout
	check(music.day_player.playing and music.night_player.playing, "Playback continues beyond track ends")
	check(music.day_player.get_playback_position() < 1.0 and music.night_player.get_playback_position() < 1.0, "Both tracks wrap back to their start")
	map.free()
	await process_frame
	check(not is_instance_valid(music), "Music is removed with the map")
	print("BARRIO MUSIC: ",failures," failures")
	quit(1 if failures else 0)

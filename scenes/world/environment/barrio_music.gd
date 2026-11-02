class_name BarrioMusic
extends Node

## Non-positional background music, independent of gameplay noise and ambience.
@export_range(-60.0, 0.0) var music_volume_db := -20.0
@export_range(0.1, 15.0) var crossfade_seconds := 5.0
var day_player: AudioStreamPlayer
var night_player: AudioStreamPlayer
var clock: DayNightCycle
var night_mix := 0.0

func _ready() -> void:
	clock = NodeUtils.find_day_night_cycle(self)
	day_player = _make_player("DayMusic", "res://assets/audio/music/harana_at_daybreak.mp3")
	night_player = _make_player("NightMusic", "res://assets/audio/music/moonlit_philippine_night.mp3")
	night_mix = _target_mix()
	_apply_volumes()
	day_player.play()
	night_player.play()

func _make_player(title: String, path: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = title
	player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	var stream := load(path).duplicate() as AudioStreamMP3
	stream.loop = true
	player.stream = stream
	add_child(player)
	return player

func _target_mix() -> float:
	return 1.0 if clock != null and clock.is_night() else 0.0

func _process(delta: float) -> void:
	# A single mix value reverses smoothly even during debug clock jumps.
	night_mix = move_toward(night_mix, _target_mix(), delta / crossfade_seconds)
	_apply_volumes()

func _apply_volumes() -> void:
	var gain := db_to_linear(music_volume_db)
	day_player.volume_linear = gain * (1.0 - night_mix)
	night_player.volume_linear = gain * night_mix

func _exit_tree() -> void:
	if day_player != null: day_player.stop()
	if night_player != null: night_player.stop()

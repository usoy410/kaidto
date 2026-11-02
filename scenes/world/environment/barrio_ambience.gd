extends Node

var creek: AudioStreamPlayer2D
var crickets: AudioStreamPlayer
var clock: DayNightCycle

func _ready() -> void:
	var music := BarrioMusic.new()
	music.name = "Music"
	add_child(music)
	clock = NodeUtils.find_day_night_cycle(self)
	creek = AudioStreamPlayer2D.new()
	creek.stream = _loop("res://assets/audio/environment/creek_v001.wav")
	creek.position = Vector2(840, 420)
	creek.max_distance = 850.0
	creek.volume_db = -24.0
	add_child(creek)
	creek.play()
	crickets = AudioStreamPlayer.new()
	crickets.stream = _loop("res://assets/audio/environment/crickets_v001.wav")
	crickets.volume_db = -30.0
	add_child(crickets)
	crickets.play()

func _loop(path: String) -> AudioStreamWAV:
	var stream := load(path).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream

func _process(_delta: float) -> void:
	if clock != null:
		crickets.volume_db = lerpf(-65.0, -30.0, maxf(smoothstep(17.0, 19.0, clock.current_hour), 1.0 - smoothstep(5.0, 7.0, clock.current_hour)))

func _exit_tree() -> void:
	if creek != null: creek.stop()
	if crickets != null: crickets.stop()

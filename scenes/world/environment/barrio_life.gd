extends Node

var residents: Array[BarrioResident] = []
var player: Player
var selected: BarrioResident

func _ready() -> void:
	call_deferred("_build")

func _build() -> void:
	player = NodeUtils.find_player(self)
	if player != null: player.interacted.connect(_interact)
	_add_resident("aling_nena_v001", "Aling Nena", Vector2(-540, -80), PackedVector2Array([Vector2(-570, -65), Vector2(-550, -30)]))
	_add_resident("mang_bert_v001", "Mang Bert", Vector2(510, -140), PackedVector2Array([Vector2(550, -90), Vector2(540, 30), Vector2(300, 260), Vector2(-120, 220), Vector2(-280, 30), Vector2(-220, -60), Vector2(200, -90), Vector2(510, -140)]))
	for i in 3:
		var home := Vector2(-760 + i * 25, 145 + i * 8)
		_add_resident("yard_chicken_v001", "", home, PackedVector2Array(), true)

	var lino := _add_resident("lino", "Lino", Vector2(205, -480), PackedVector2Array([Vector2(192, -495), Vector2(251, -475), Vector2(282, -505)]))
	if lino != null:
		lino.agawan_playmate = true
		lino.sprite.offset.y = -52.0

func _add_resident(art: String, title: String, home: Vector2, stops: PackedVector2Array, chicken := false) -> BarrioResident:
	var path := "res://scenes/characters/common/" + art.trim_suffix("_v001") + "_animated_frames.tres"
	if not ResourceLoader.exists(path): return null
	var resident := BarrioResident.new()
	resident.name = art.to_pascal_case() + str(residents.size())
	resident.animation_frames = load(path)
	resident.routine_offset = float(residents.size()) * 0.37
	resident.pause = 0.6 + resident.routine_offset
	resident.stop_index = residents.size() % maxi(stops.size(), 1)
	resident.greeting_name = title
	resident.home = home
	resident.position = home
	resident.stops = stops
	resident.chicken = chicken
	get_parent().add_child(resident)
	residents.append(resident)
	get_parent().get_node("BarrioAtmosphere")._add_shadow(resident, Vector2(12, 4) if chicken else Vector2(22, 8))
	return resident

func _process(_delta: float) -> void:
	selected = null
	if player == null: return
	var coord := NodeUtils.find_taguan_coordinator(self)
	var available := coord == null or int(coord.phase) == 0
	var nearest := 60.0
	for resident in residents:
		if resident.chicken: continue
		if resident.speaking <= 0.0: resident.bubble.hide()
		var distance := resident.global_position.distance_to(player.global_position)
		if available and distance < nearest:
			selected = resident
			nearest = distance
	# Existing game interactions take priority when their proximity areas overlap.
	for kid in get_parent().get_node("Playmates").get_children():
		if kid.global_position.distance_to(player.global_position) < 70.0: selected = null
	if selected != null and selected.speaking <= 0.0:
		selected.bubble.text = selected.greeting_name + " · Interact"
		selected.bubble.show()

func _interact() -> void:
	if selected != null: selected.greet()

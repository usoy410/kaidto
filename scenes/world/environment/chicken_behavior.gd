class_name ChickenBehavior
extends RefCounted

## Random ground-safe wandering and one chance to startle per human encounter.
const NEAR_RADIUS := 48.0
const RUN_RADIUS := 110.0
var bird: BarrioResident
var rng := RandomNumberGenerator.new()
var encounters := {}
var cooldown := 0.0
var scan_wait := 0.0
var fleeing := false
var fluttering := false
var flight_time := 0.0
var flight_duration := 0.0

func _init(resident: BarrioResident) -> void:
	bird = resident
	rng.randomize()

func plan_roam() -> void:
	var space := bird.get_world_2d().direct_space_state
	# Short clear steps can explore the whole connected village without fixed stops.
	for attempt in 12:
		var goal: Vector2 = bird.global_position + Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(45.0, 135.0)
		if PlaymatePathPlanner.is_segment_clear(bird.global_position, goal, space):
			bird.route = PackedVector2Array([goal])
			return

func tick(delta: float, resting: bool) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	flight_time += delta
	if resting or bird.route.is_empty(): stop_fleeing()
	var lift := 0.0
	if fluttering and flight_time < flight_duration:
		lift = sin(PI * flight_time / flight_duration) * 18.0
		bird.sprite.rotation = sin(flight_time * 38.0) * 0.10
	else:
		fluttering = false
		bird.sprite.rotation = 0.0
	bird.sprite.position.y = -lift
	scan_wait -= delta
	if resting or scan_wait > 0.0: return
	scan_wait = 0.25
	var map := bird.get_parent()
	var humans: Array[Node] = []
	for title in ["Player", "Tanod"]:
		var actor := map.get_node_or_null(title)
		if actor != null: humans.append(actor)
	var kids := map.get_node_or_null("Playmates")
	if kids != null: humans.append_array(kids.get_children())
	var life := map.get_node_or_null("BarrioLife")
	if life != null:
		for resident in life.residents:
			if not resident.chicken: humans.append(resident)
	var present := {}
	for human in humans:
		if not is_instance_valid(human) or not human is Node2D or not human.is_visible_in_tree(): continue
		var id := human.get_instance_id()
		var distance := bird.global_position.distance_to(human.global_position)
		if distance > RUN_RADIUS + 24.0: continue
		present[id] = true
		var rushing := false
		if human is CharacterBody2D:
			rushing = human.velocity.length() > 140.0 and human.velocity.dot(human.global_position.direction_to(bird.global_position)) > 25.0
		var level := 2 if rushing and distance < RUN_RADIUS else (1 if distance < NEAR_RADIUS else 0)
		if level <= int(encounters.get(id, 0)): continue
		encounters[id] = level
		if cooldown <= 0.0 and not fleeing:
			try_startle(human.global_position, level == 2)
	for id in encounters.keys():
		if not present.has(id): encounters.erase(id)

func try_startle(human_position: Vector2, rushing: bool) -> bool:
	if cooldown > 0.0 or fleeing or bird.should_rest(): return false
	cooldown = rng.randf_range(5.0, 9.0)
	if rng.randf() >= (0.70 if rushing else 0.25): return false
	return escape_from(human_position, rng.randf() < 0.30)

func escape_from(human_position: Vector2, flutter: bool) -> bool:
	var away := human_position.direction_to(bird.global_position)
	if away.is_zero_approx(): away = Vector2.from_angle(rng.randf_range(-PI, PI))
	var space := bird.get_world_2d().direct_space_state
	# Never fly through houses, fences or the forest boundary; try shorter escapes.
	for distance in [110.0, 75.0, 40.0]:
		for angle in [0.0, -0.55, 0.55, -1.0, 1.0]:
			var goal: Vector2 = bird.global_position + away.rotated(angle) * distance
			if not PlaymatePathPlanner.is_segment_clear(bird.global_position, goal, space): continue
			bird.route = PackedVector2Array([goal])
			bird.pause = 0.0
			fleeing = true
			fluttering = flutter
			flight_time = 0.0
			flight_duration = distance / (105.0 if flutter else 80.0)
			return true
	return false

func stop_fleeing() -> void:
	fleeing = false
	fluttering = false
	bird.sprite.position.y = 0.0
	bird.sprite.rotation = 0.0

func speed() -> float:
	return (105.0 if fluttering else 80.0) if fleeing else 26.0
